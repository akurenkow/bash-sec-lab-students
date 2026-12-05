## Таймлайн:

### Первый запрос sqlmap: `Nov 20 13:05:04`

```
cat /tmp/timeline.txt | grep "sqlmap" | head -1
```

```
Nov 20 13:05:04 45.155.204.13 - - 20/Nov/2026:13:05:04 +0300 "GET /login.php HTTP/1.1" 200 4137 "sqlmap/1.7.4#stable (https://sqlmap.org)"
```

### Загрузка шелла:

```
cat /tmp/timeline.txt | grep "upload.php"
```

```
Nov 20 13:05:56 45.155.204.13 - - 20/Nov/2026:13:05:56 +0300 "GET /upload.php HTTP/1.1" 200 1474 "sqlmap/1.7.4#stable (https://sqlmap.org)"
Nov 20 19:02:14 45.155.204.13 - - 20/Nov/2026:19:02:14 +0300 "POST /upload.php HTTP/1.1" 200 512 "Mozilla/5.0"
```

### Успешный ssh вход `deploy`:

```
cat /tmp/timeline.txt | grep "Accepted" | grep "deploy"
```

```
Nov 20 23:47:03 server sshd[4490]: Accepted password for deploy from 103.75.190.28 port 51443 ssh2
```

### Первое соединение на 4444:

```
cat /tmp/timeline.txt | grep "4444" | head -1
```

```
Nov 21 00:15:35 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=43114 DPT=4444 LEN=292
```

### Передача на 8080 (эксфильтрация):

```
cat /tmp/timeline.txt | grep "8080"
```

```
Nov 21 01:20:44 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=51102 DPT=8080 LEN=59674
Nov 21 01:21:44 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=51102 DPT=8080 LEN=49288
Nov 21 01:22:44 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=51102 DPT=8080 LEN=44851
Nov 21 01:23:44 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=51102 DPT=8080 LEN=40769
Nov 21 01:24:44 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=51102 DPT=8080 LEN=42279
Nov 21 01:25:44 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=51102 DPT=8080 LEN=49323
```

### Вход пользователя support:

```
cat /tmp/timeline.txt | grep "Accepted" | grep "support"
```

```
Nov 21 00:57:55 server sshd[4712]: Accepted password for support from 103.75.190.28 port 52210 ssh2
```

### Сколько времени прошло от входа deploy до начала маячка?

Вход `deploy`:
```
cat /tmp/timeline.txt | grep "Accepted" | grep "deploy"
```

```
Nov 20 23:47:03 server sshd[4490]: Accepted password for deploy from 103.75.190.28 port 51443 ssh2
```

Начало работы маячка:
```
cat /tmp/timeline.txt | grep "4444" | head -1
```

```
Nov 21 00:15:35 fw kernel: IN= OUT=eth0 SRC=10.0.0.5 DST=203.0.113.50 PROTO=TCP SPT=43114 DPT=4444 LEN=292
```

Подсчет времени одной командой:
```
date -u -d "@$(( $(date -d "$(grep "4444" /tmp/timeline.txt | head -1 | awk '{print $1,$2,$3}')" +%s) - $(date -d "$(grep "Accepted.*deploy" /tmp/timeline.txt | head -1 | awk '{print $1,$2,$3}')" +%s) ))" +%H:%M:%S
```

```
00:28:32
```

### Зачем атакующему понадобился SSH, если веб-шелл уже работал?

Веб-шелл ограничен рамками веб-сервера и одного HTTP-запроса, тогда как SSH даёт полноценную интерактивную сессию в системе.
