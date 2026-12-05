#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C

if (( $# > 2 )); then
    printf 'Использование: %s [каталог_логов [файл_отчёта]]\n' "$0" >&2
    exit 2
fi

task_dir=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
data_dir=${1:-"$task_dir/../../data3"}
report=${2:-"$task_dir/report.md"}
web_logs=(access.log access.log.1 access.log.2.gz)
if [[ $data_dir != /* ]]; then data_dir=$PWD/$data_dir; fi

for log in "${web_logs[@]}" auth.log firewall.log netstat.txt shell_history.txt; do
    source_path=$data_dir/$log
    if [[ ! -f $source_path || ! -r $source_path ]]; then
        printf 'Не удаётся прочитать журнал: %s\n' "$source_path" >&2
        exit 1
    fi
    if [[ $report -ef $source_path ]]; then
        printf 'Путь отчёта совпадает с исходным журналом: %s\n' "$report" >&2
        exit 1
    fi
done

read_web_logs() {
    local log
    for log in "${web_logs[@]}"; do
        {
            if [[ $log == *.gz ]]; then
                gzip -cd -- "$data_dir/$log"
            else
                cat -- "$data_dir/$log"
            fi
        } | awk -v file="$log" '{ print file, NR, $0 }' || return 1
    done
}

temp_report=$(mktemp -- "${report}.tmp.XXXXXX")
trap 'rm -f -- "$temp_report"' EXIT

read_web_logs | TZ=UTC0 awk -v host='10.0.0.5' '
    BEGIN {
        split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", names)
        for (i in names) month[names[i]] = i
        ipv4 = "^[0-9]+\\.[0-9]+\\.[0-9]+\\.[0-9]+$"
    }

    function timestamp(mon, day, clock, y) {
        return sprintf("%04d-%02d-%02d %s", y, month[mon], day, clock)
    }

    function record(key, time, ref) {
        count[key]++
        if (!(key in first) || time < first[key]) {
            first[key] = time
            first_ref[key] = ref
        }
        if (!(key in last) || time > last[key]) {
            last[key] = time
            last_ref[key] = ref
        }
    }

    function refs(key) {
        if (first_ref[key] == last_ref[key]) return "`" first_ref[key] "`"
        return "`" first_ref[key] "`, `" last_ref[key] "`"
    }

    function event(key, label) {
        if (key in first) timeline[key] = label
    }

    FILENAME == "-" {
        if ($3 !~ ipv4 || $6 !~ /^\[/ || $7 !~ /^[+-][0-9][0-9][0-9][0-9]\]$/) next
        split(substr($6, 2), date, /[\/:]/)
        if (!(date[2] in month) || date[3] !~ /^[0-9][0-9][0-9][0-9]$/) next
        if (!year) {
            year = date[3]
            zone = substr($7, 1, 5)
        }
        ref = $1 ":" $2
        time = timestamp(date[2], date[1], date[4] ":" date[5] ":" date[6], date[3])
        ip = $3
        n = split($0, quoted, "\"")
        split(quoted[2], request, " ")
        split(quoted[3], response, " ")
        path = request[2]
        sub(/\?.*/, "", path)
        web_requests++

        if (response[1] !~ /^[0-9][0-9][0-9]$/) next
        if (tolower(quoted[n - 1]) ~ /^sqlmap\//) {
            record("scan " ip, time, ref)
            scanners[ip] = 1
            scan_status[ip, response[1]]++
            target = toupper(request[2])
            if (target ~ /UNION(%20|\+)(ALL(%20|\+))?SELECT/) record("sqli " ip, time, ref)
            if (target ~ /FROM(%20|\+)USERS/ && target ~ /LOGIN/ && target ~ /PASS/) {
                key = "db-users " ip
                if (!(key in last) || time > last[key]) db_status[ip] = response[1]
                record(key, time, ref)
            }
        }
        if (response[1] !~ /^2[0-9][0-9]$/) next
        if (request[1] == "POST" && path == "/upload.php") {
            record("upload " ip, time, ref)
            uploaders[ip] = 1
        }
        if (path == "/uploads/shell.php") record("shell " ip, time, ref)
        next
    }

    FILENAME == ARGV[2] && $5 ~ /^sshd\[[0-9]+\]:$/ && $1 in month {
        ip = ""
        for (i = 7; i < NF; i++) if ($i == "from") ip = $(i + 1)
        if (ip !~ ipv4) next
        time = timestamp($1, $2, $3, year)
        ref = "auth.log:" FNR
        if ($6 == "Failed" && $7 == "password") record("failed " ip, time, ref)
        if ($6 == "Accepted") {
            accepted[ip]++
            if ($9 == "deploy" || $9 == "support") {
                if (!($9 in ssh_ip) || time < first[$9]) ssh_ip[$9] = ip
                record($9, time, ref)
            }
            if ($9 == "root") record("root-login", time, ref)
        }
        next
    }

    FILENAME == ARGV[3] && $1 in month {
        for (key in field) delete field[key]
        for (i = 6; i <= NF; i++) {
            split($i, kv, "=")
            if (length(kv[1]) && index($i, "=")) field[kv[1]] = kv[2]
        }
        ip = field["DST"]
        if (field["SRC"] != host || ip !~ ipv4 || field["OUT"] == "" || field["PROTO"] != "TCP") next
        ref = "firewall.log:" FNR
        time = timestamp($1, $2, $3, year)
        if (field["DPT"] == 4444) {
            key = "beacon " ip
            record(key, time, ref)
            split($3, clock, ":")
            seconds = mktime(year " " month[$1] " " $2 " " clock[1] " " clock[2] " " clock[3])
            if (ip in previous) {
                gap = seconds - previous[ip]
                if (gap < 0) unordered[ip] = 1
                if (!(ip in shortest) || gap < shortest[ip]) shortest[ip] = gap
                if (!(ip in longest) || gap > longest[ip]) longest[ip] = gap
            }
            previous[ip] = seconds
            beacon_ip[ip] = 1
        }
        if (field["DPT"] == 8080 && field["LEN"] ~ /^[0-9]+$/) {
            record("transfer " ip, time, ref)
            bytes[ip] += field["LEN"]
        }
        next
    }

    FILENAME == ARGV[4] && $1 == "tcp" && index($4, host ":") == 1 {
        split($5, remote, ":")
        if (remote[1] !~ ipv4) next
        ref = "netstat.txt:" FNR
        if (remote[2] == 4444 && $6 == "ESTABLISHED" && $7 ~ /^[0-9]+\/bash$/) {
            bash_socket[remote[1]] = $7
            bash_socket_ref[remote[1]] = ref
        }
        if (remote[2] == 8080 && $6 == "TIME_WAIT") time_wait_ref[remote[1]] = ref
        if ($4 == host ":22" && $6 == "ESTABLISHED" && $7 ~ /^[0-9]+\/sshd:$/ && $8 == "support") {
            support_socket[remote[1]] = ref
        }
        next
    }

    FILENAME == ARGV[5] {
        ref = "shell_history.txt:" FNR
        if (/^[[:space:]]*sudo useradd .* support([[:space:]]|$)/) useradd = ref
        if (/support:.*chpasswd/) chpasswd = ref
        if (/usermod .* sudo support([[:space:]]|$)/) sudo_group = ref
        if (/\/root\/\.ssh\/authorized_keys/) root_key = ref
        if (/\/dev\/tcp\// && /crontab -([[:space:]]|$)/) {
            cron = ref
            if (match($0, /\*\/[0-9]+ \* \* \* \*/)) cron_schedule = substr($0, RSTART, RLENGTH)
        }
        if (/\/etc\/shadow([[:space:]]|$)/) shadow = ref
        if (/^[[:space:]]*tar .* \/tmp\/\.cache\.tar\.gz \/etc \/home([[:space:]]|$)/) archive = ref
        if (/curl .*\/tmp\/\.cache\.tar\.gz/ && match($0, /[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+:8080\//)) {
            split(substr($0, RSTART, RLENGTH), remote, ":")
            upload_ref[remote[1]] = ref
        }
        if (/^[[:space:]]*rm .*\/tmp\/\.cache\.tar\.gz([[:space:]]|$)/) remove_archive = ref
        if (/^[[:space:]]*sed / && /\/var\/log\/auth\.log/ && match($0, /\/[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\//)) {
            erase_ip = substr($0, RSTART + 1, RLENGTH - 2)
            erase_log = ref
        }
        if (/^[[:space:]]*history -c([[:space:]]|$)/) clear_history = ref
        next
    }

    END {
        if (!year) {
            print "Не удалось определить год и смещение по веб-журналам." > "/dev/stderr"
            exit 1
        }

        for (ip in beacon_ip) {
            if (ip in bash_socket && (!(c2 in bash_socket) || count["beacon " ip] > count["beacon " c2])) c2 = ip
        }
        for (ip in beacon_ip) {
            if (!(c2 in bash_socket) && (c2 == "" || count["beacon " ip] > count["beacon " c2])) c2 = ip
        }
        for (key in count) {
            if (key !~ /^failed / || count[key] < 2) continue
            ip = substr(key, 8)
            if (!(ip in accepted) && (noise == "" || count[key] > count["failed " noise])) noise = ip
        }

        for (ip in scanners) {
            if (scanner == "" || first["scan " ip] < first["scan " scanner]) scanner = ip
        }
        for (ip in uploaders) {
            key = "upload " ip
            if (count["shell " ip] && first[key] <= last["shell " ip] && (uploader == "" || first[key] < first["upload " uploader])) uploader = ip
        }
        upload = "upload " uploader
        shell = "shell " uploader
        reuse = "shell " ssh_ip["deploy"]
        beacon = "beacon " c2
        transfer = "transfer " c2
        web_shell = uploader != ""
        incident = web_shell || (useradd && sudo_group && count["support"]) || (c2 in bash_socket)

        print "# Отчёт об инциденте на сервере " host
        print ""
        printf "Проверено %d HTTP-запросов из трёх ротаций. Для syslog год и смещение взяты из веб-журнала (UTC%s).\n", web_requests, zone
        print ""
        print "## 1. Вердикт"
        print ""
        if (incident) {
            print "**Инцидент подтверждён.**\n"
            if (web_shell) print "- После успешного POST к `/upload.php` тот же адрес обращался к `/uploads/shell.php` (" refs(upload) ", " refs(shell) ")."
            if (useradd && sudo_group && count["support"]) print "- По SSH вошли под созданной учёткой `support` с правами `sudo` (`" useradd "`, `" sudo_group "`, " refs("support") ")."
            if (c2 in bash_socket) print "- Снимок сети связывает исходящее соединение на `" c2 ":4444` с Bash (`" bash_socket_ref[c2] "`)."
        } else {
            print "**Инцидент не подтверждён по имеющимся записям.**"
        }

        print "\n## 2. Атакующие IP и их роли\n"
        for (ip in scanners) {
            key = "scan " ip
            printf "- `%s` — веб-разведка с User-Agent `sqlmap`. Начало в %s, запросов sqlmap — %d, из них HTTP 200 — %d, 404 — %d, 500 — %d (%s).\n", ip, first[key], count[key], scan_status[ip, 200], scan_status[ip, 404], scan_status[ip, 500], refs(key)
            if (count["sqli " ip]) printf "  - Признак SQL-инъекции обнаружен в %d запросах с `UNION SELECT` (%s).\n", count["sqli " ip], refs("sqli " ip)
            if (count["db-users " ip]) printf "  - Запрос на получение логинов и паролей из `users` получил HTTP %s. Для проверки выгрузки строк потребуются журналы БД или ответы приложения (%s).\n", db_status[ip], refs("db-users " ip)
        }
        if (web_shell) printf "- `%s` — вероятная загрузка веб-шелла. С этого IP зарегистрировано %d успешных обращений к шеллу (%s, %s).\n", uploader, count[shell], refs(upload), refs(shell)
        if (count["deploy"]) {
            printf "- `%s` — успешный SSH-вход `deploy` (%s).", ssh_ip["deploy"], refs("deploy")
            key = "failed " ssh_ip["deploy"]
            if (count[key]) printf " Для того же IP зафиксировано %d отказов (%s).", count[key], refs(key)
            print ""
        }
        if (count["support"]) printf "- `%s` — успешный SSH-вход `support` (%s).\n", ssh_ip["support"], refs("support")
        if (count[reuse] && reuse != shell) printf "- `%s` также обращался к веб-шеллу (%s).\n", ssh_ip["deploy"], refs(reuse)
        if (noise != "") printf "- `%s` — отдельный перебор SSH. В журнале %d отказов и 0 успешных входов с этого IP (%s).\n", noise, count["failed " noise], refs("failed " noise)
        if (c2 != "") {
            printf "- `%s` — вероятный C2. На TCP/4444 зафиксировано %d исходящих записей с `%s` с %s по %s (%s).", c2, count[beacon], host, first[beacon], last[beacon], refs(beacon)
            if (c2 in shortest && !unordered[c2]) printf " Интервалы между записями составляют %d–%d с.", shortest[c2], longest[c2]
            if (c2 in bash_socket) printf " В `netstat` соединение в состоянии `ESTABLISHED`, процесс `%s` (`%s`).", bash_socket[c2], bash_socket_ref[c2]
            print ""
        }

        print "\n## 3. Хронология\n"
        event("scan " scanner, "Первый запрос sqlmap")
        if (web_shell && first[upload] <= first[shell]) {
            event(upload, "Успешный POST к `/upload.php`, затем обращение к веб-шеллу в " first[shell] " (`" first_ref[shell] "`)")
        } else if (web_shell) {
            event(upload, "Успешный POST к `/upload.php`")
        }
        event("deploy", "Успешный вход `deploy` по SSH")
        event(beacon, "Первая запись предполагаемого C2 на TCP/4444")
        event("support", "Успешный вход `support` по SSH")
        if (reuse != shell) event(reuse, "Обращение к веб-шеллу с адреса SSH-входа `deploy`")
        event(transfer, "Начало предполагаемой эксфильтрации на TCP/8080")
        print "| Время (UTC" zone ") | Событие | Источник |"
        print "| --- | --- | --- |"
        for (i = 1; i <= 7; i++) {
            earliest = ""
            for (key in timeline) if (earliest == "" || first[key] < first[earliest]) earliest = key
            if (earliest == "") break
            printf "| %s | %s | `%s` |\n", first[earliest], timeline[earliest], first_ref[earliest]
            delete timeline[earliest]
        }

        print "\n## 4. Скомпрометированные учётные записи и закрепление\n"
        if (count["deploy"]) print "- `deploy` — скомпрометированная учётная запись. Журнал подтверждает успешный вход (" refs("deploy") "). Источник пароля неизвестен."
        if (useradd) {
            printf "- `support` — созданная учётная запись (`%s`).", useradd
            if (chpasswd) printf " В истории есть установка пароля (`%s`).", chpasswd
            if (sudo_group) printf " Учётку добавили в группу `sudo` (`%s`).", sudo_group
            if (count["support"]) printf " Вход подтверждает `auth.log` (%s).", refs("support")
            if (ssh_ip["support"] in support_socket) printf " В снимке сети видна её SSH-сессия (`%s`).", support_socket[ssh_ip["support"]]
            print ""
        }
        if (root_key) {
            printf "- `root` — под угрозой: в истории есть запись о помещении постороннего ключа в `/root/.ssh/authorized_keys` (`%s`).", root_key
            if (!count["root-login"]) printf " В `auth.log` 0 успешных SSH-входов `root`."
            print ""
        }
        if (cron) printf "- В истории есть добавление задания cron для обратного подключения (`%s`, расписание `%s`).\n", cron, cron_schedule
        if (web_shell) printf "- На веб-уровне `/uploads/shell.php` оставался доступен после загрузки. Последний успешный запрос с адреса загрузки отмечен в %s (`%s`).\n", last[shell], last_ref[shell]
        if (erase_log || clear_history || remove_archive) print "\n### Заметание следов\n"
        if (remove_archive) printf "- В истории есть команда удаления временного архива (`%s`).\n", remove_archive
        if (erase_log) {
            printf "- Правка `auth.log` нацелена на строки с `%s` (`%s`).", erase_ip, erase_log
            if (count["deploy"] && erase_ip != ssh_ip["deploy"]) printf " Эта правка пропускает запись о входе `deploy` с адреса `%s` (%s).", ssh_ip["deploy"], refs("deploy")
            if (count["support"] && erase_ip != ssh_ip["support"]) printf " Вход `support` с `%s` также сохранился (%s).", ssh_ip["support"], refs("support")
            print ""
        }
        if (clear_history) printf "- `history -c` очищает историю текущего сеанса в памяти. Сохранённый артефакт `shell_history.txt` содержит и предыдущие команды, и саму попытку очистки (`%s`).\n", clear_history

        print "\n## 5. Что украдено и в каком объёме\n"
        if (archive) printf "- Вероятное содержимое выгрузки — архив `/tmp/.cache.tar.gz` с `/etc` и `/home` (`%s`).\n", archive
        if (shadow) printf "- В истории есть обращение к `/etc/shadow` (`%s`). Доступ к содержимому файла по истории не подтверждается.\n", shadow
        if (c2 in upload_ref) printf "- В истории зафиксирована команда отправки этого архива на `%s:8080` (`%s`).\n", c2, upload_ref[c2]
        if (count[transfer]) {
            printf "- На `%s:8080` с `%s` учтено %d исходящих записей: **%d байт (%.2f КиБ)** по сумме `LEN` (%s). Это наблюдаемый сетевой объём. Содержимое передачи и точный размер архива по метаданным установить нельзя.\n", c2, host, count[transfer], bytes[c2], bytes[c2] / 1024, refs(transfer)
        } else {
            print "- В журнале файрвола нет подходящих записей для расчёта объёма передачи на адрес C2."
        }
        if (c2 in time_wait_ref) printf "- Снимок сети показывает `TIME_WAIT` для TCP/8080 (`%s`). Соединение закрылось, результат приёма файла на стороне получателя неизвестен.\n", time_wait_ref[c2]
    }
' - "$data_dir/auth.log" "$data_dir/firewall.log" "$data_dir/netstat.txt" "$data_dir/shell_history.txt" > "$temp_report"

cat >> "$temp_report" <<'MARKDOWN'

## 6. Меры в порядке приоритета

1. Изолировать сервер от сети и заблокировать наблюдаемые направления C2 и выгрузки. Сохранить журналы, сетевой снимок, образ диска и доступные данные из памяти.
2. Завершить подозрительные SSH-сеансы, заблокировать `deploy` до смены пароля и отключить `support`. После сохранения доказательств удалить `support` из `sudo` и удалить учётную запись.
3. Отозвать посторонний ключ из `/root/.ssh/authorized_keys` и проверить остальные ключи, настройки `sudo` и задания cron. Удалить выявленное задание cron после сохранения копии.
4. С чистого узла сменить пароль `deploy` и ротировать SSH-ключи, пароли БД, токены и другие секреты, доступные из `/etc` и `/home`. Определить круг затронутых пользователей приложения по журналам БД.
5. Сохранить копию веб-шелла для расследования и удалить его. Закрыть SQL-инъекцию параметризованными запросами и запретить исполнение PHP в каталоге загрузок.
6. Восстановить сервер из доверенного образа. Перед возвращением в сеть проверить целостность, поискать те же индикаторы на соседних узлах и включить удалённое хранение журналов и оповещения.

## Команды проверки

Выполняйте команды из каталога с логами (`data3` для исходного набора). В отчёте указаны имена файлов и номера строк. Команды выводят метаданные запросов и признаки из истории без содержимого HTTP-параметров и паролей.

```bash
# Веб-разведка, SQLi, загрузка, веб-шелл и подсчёт всех запросов.
for file in access.log access.log.1 access.log.2.gz; do
    if [[ $file == *.gz ]]; then gzip -cd -- "$file"; else cat -- "$file"; fi |
        awk -v file="$file" '
            tolower($0) ~ /sqlmap\// || $7 ~ /^\/(upload\.php|uploads\/shell\.php)(\?|$)/ {
                query = toupper($7)
                tags = (query ~ /UNION(%20|\+)(ALL(%20|\+))?SELECT/ ? "UNION SELECT" : "")
                if (query ~ /FROM(%20|\+)USERS/ && query ~ /LOGIN/ && query ~ /PASS/) tags = tags " users:login,pass"
                sub(/\?.*/, "", $7)
                print file ":" NR, $1, $4, $5, $6, $7, $9, tags
            }
            END {print file ":", NR, "запросов"}'
done

# SSH-входы и число отказов по каждому адресу.
awk '/sshd\[[0-9]+\]: (Accepted|Failed password)/ {
         if ($6 == "Accepted") print FILENAME ":" FNR, $0
         else for (i = 7; i < NF; i++) if ($i == "from") failed[$(i+1)]++
     }
     END {for (ip in failed) print ip, failed[ip], "отказов"}' auth.log

# Снимок соединений и число записей, интервалы и объём по каждому адресу назначения.
awk '$4 ~ /^10\.0\.0\.5:/ && ($4 ~ /:22$/ || $5 ~ /:(4444|8080)$/) {print FILENAME ":" FNR, $0}' netstat.txt
TZ=UTC0 awk -v src=10.0.0.5 '
    BEGIN {split("Jan Feb Mar Apr May Jun Jul Aug Sep Oct Nov Dec", names); for (i in names) month[names[i]] = i}
    {
        for (key in field) delete field[key]
        for (i = 6; i <= NF; i++) {split($i, kv, "="); field[kv[1]] = kv[2]}
        if (field["SRC"] != src || field["PROTO"] != "TCP" || field["OUT"] == "") next
        dst = field["DST"]
        if (field["DPT"] == 4444) {
            split($3, t, ":")
            now = mktime("2000 " month[$1] " " $2 " " t[1] " " t[2] " " t[3])
            if (dst in prev) print dst, now - prev[dst], "с между записями на TCP/4444"
            prev[dst] = now
            print FILENAME ":" FNR, $1, $2, $3, dst, "TCP/4444"
        }
        if (field["DPT"] == 8080 && field["LEN"] ~ /^[0-9]+$/) {
            packets[dst]++
            sum[dst] += field["LEN"]
            print FILENAME ":" FNR, $1, $2, $3, dst, "TCP/8080", "LEN=" field["LEN"]
        }
    }
    END {for (dst in sum) printf "%s: %d записей, %d байт (%.2f КиБ)\n", dst, packets[dst], sum[dst], sum[dst]/1024}' firewall.log

# Признаки закрепления, архивирования, передачи и очистки истории.
awk '/useradd|chpasswd|usermod|authorized_keys|crontab -|\/etc\/shadow|\.cache\.tar\.gz|\/var\/log\/auth\.log|history -c/ {
    printf "%s:%d", FILENAME, FNR
    for (i = 1; i <= NF; i++)
        if ($i ~ /^(useradd|chpasswd|usermod|support|sudo|crontab|tar|curl|rm|sed|history|\/etc|\/home|\/etc\/shadow|\/root\/\.ssh\/authorized_keys|\/tmp\/\.cache\.tar\.gz|\/var\/log\/auth\.log)$/ ||
            $i ~ /^http:\/\/[0-9.]+:8080\/[[:alnum:]_-]+$/) printf " %s", $i
    if (/crontab -/ && /\/dev\/tcp\// && match($0, /\*\/[0-9]+ \* \* \* \*/)) printf " cron=%s (обратное подключение)", substr($0, RSTART, RLENGTH)
    if (/\/var\/log\/auth\.log/ && match($0, /\/[0-9]+\.[0-9]+\.[0-9]+\.[0-9]+\//)) printf " IP=%s", substr($0, RSTART+1, RLENGTH-2)
    print ""
}' shell_history.txt
```
MARKDOWN

mv -fT -- "$temp_report" "$report"
printf 'Отчёт записан в %s\n' "$report"
