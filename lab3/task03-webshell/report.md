### Команды, которые выполнял атакующий:

```
grep "45.155.204.13" data3/access.log  | grep -oE 'cmd=[A-Za-z0-9+/=]+' | sed 's/cmd=//'   | while read c; do echo "$c" | base64 -d; echo; done
```

```
id
whoami
uname -a
cat /etc/passwd
ls -la /home/
find / -perm -4000 2>/dev/null
cat /etc/shadow
iptables -L
netstat -antp
crontab -l
```

### Какие 2 команды - прямая попытка украсть пароли?

`cat /etc/password` и `cat /etc/shadow`

### Какой User-Agent у обращений к шеллу? Почему это подозрительно для «браузера»?

`curl/7.81.0`, что говорит об автоматизированных запросах.

### В ночь на 21 Nov шелл дёрнули ещё раз — с какого IP? Совпадает ли он с IP сканера из задания 2? Что это меняет в картине атаки?

Обращение было с другого адреса, это либо другой атакующий, либо тот-же, но уже с другого IP. Это требует полной проверки действий, выполнявшихся с этого адреса.

```
grep "21/Nov" data3/access.log  | grep "shell"
```

```
103.75.190.28 - - [21/Nov/2026:00:58:41 +0300] "GET /uploads/shell.php?cmd=aWQ= HTTP/1.1" 200 74 "curl/7.81.0"
```

Однако, других действий с этого адреса не совершалось.
```
{ cat data3/access.log data3/access.log.1; zcat data3/access.log.2.gz; }   | grep "103.75.190.28"
```

```
103.75.190.28 - - [21/Nov/2026:00:58:41 +0300] "GET /uploads/shell.php?cmd=aWQ= HTTP/1.1" 200 74 "curl/7.81.0"
```
