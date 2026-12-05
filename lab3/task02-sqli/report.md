### С какого IP и когда началось сканирование (первая строка sqlmap)?

```
grep "sqlmap" data3/access.log.1 | head -1 | awk '{print $4}' | tr -d '[]'
```

```
20/Nov/2026:13:05:04
```

### Сколько запросов с UNION?

```
grep -c "UNION" data3/access.log.1
```

```
6
```

### Какую таблицу атакующий слил в финальном UNION-запросе (подсказка: FROM ____)? Что он оттуда хотел получить?

Кажется, он ничего не слил, поскольку запросы вернули 500, в том числе и финальный к таблице users.

```
{ cat data3/access.log data3/access.log.1; zcat data3/access.log.2.gz; }   | grep "UNION" | grep "FROM"
```

```
45.155.204.13 - - [20/Nov/2026:13:05:33 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,table_name,3%20FROM%20information_schema.tables HTTP/1.1" 500 477 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:37 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,column_name,3%20FROM%20information_schema.columns HTTP/1.1" 500 200 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:40 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,concat(login,0x3a,pass),3%20FROM%20users HTTP/1.1" 500 526 "sqlmap/1.7.4#stable (https://sqlmap.org)"
```

### Какие ответы сервера (коды) получал сканер? Много ли 500 — что это значит?

12 запросов с кодом 500, это значит, что на сервере возникла ошибка и скорее всего сканер не получил данные в ответе.

```
{ cat data3/access.log data3/access.log.1; zcat data3/access.log.2.gz; } | grep "500"
```

```
45.155.204.13 - - [20/Nov/2026:13:05:08 +0300] "GET /login.php?id=1%27 HTTP/1.1" 500 340 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:12 +0300] "GET /login.php?id=1%22 HTTP/1.1" 500 291 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:16 +0300] "GET /login.php?id=1%20AND%201=1 HTTP/1.1" 500 322 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:30 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,version(),3 HTTP/1.1" 500 363 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:33 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,table_name,3%20FROM%20information_schema.tables HTTP/1.1" 500 477 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:37 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,column_name,3%20FROM%20information_schema.columns HTTP/1.1" 500 200 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:40 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,concat(login,0x3a,pass),3%20FROM%20users HTTP/1.1" 500 526 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:42 +0300] "GET /admin HTTP/1.1" 500 351 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:45 +0300] "GET /admin.php HTTP/1.1" 500 567 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:47 +0300] "GET /.env HTTP/1.1" 500 540 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:49 +0300] "GET /.git/config HTTP/1.1" 500 471 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:52 +0300] "GET /wp-login.php HTTP/1.1" 500 492 "sqlmap/1.7.4#stable (https://sqlmap.org)"
```

### IP и время начала атаки:

```
{ cat data3/access.log data3/access.log.1; zcat data3/access.log.2.gz; } | grep "45.155.204.13"
```

```
45.155.204.13 - - [20/Nov/2026:19:02:14 +0300] "POST /upload.php HTTP/1.1" 200 512 "Mozilla/5.0"
45.155.204.13 - - [20/Nov/2026:19:02:31 +0300] "GET /uploads/shell.php HTTP/1.1" 200 87 "Mozilla/5.0"
45.155.204.13 - - [20/Nov/2026:19:04:21 +0300] "GET /uploads/shell.php?cmd=aWQ= HTTP/1.1" 200 352 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:04:49 +0300] "GET /uploads/shell.php?cmd=d2hvYW1p HTTP/1.1" 200 226 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:05:23 +0300] "GET /uploads/shell.php?cmd=dW5hbWUgLWE= HTTP/1.1" 200 275 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:05:44 +0300] "GET /uploads/shell.php?cmd=Y2F0IC9ldGMvcGFzc3dk HTTP/1.1" 200 327 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:06:12 +0300] "GET /uploads/shell.php?cmd=bHMgLWxhIC9ob21lLw== HTTP/1.1" 200 108 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:06:49 +0300] "GET /uploads/shell.php?cmd=ZmluZCAvIC1wZXJtIC00MDAwIDI+L2Rldi9udWxs HTTP/1.1" 200 703 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:07:09 +0300] "GET /uploads/shell.php?cmd=Y2F0IC9ldGMvc2hhZG93 HTTP/1.1" 200 742 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:07:30 +0300] "GET /uploads/shell.php?cmd=aXB0YWJsZXMgLUw= HTTP/1.1" 200 438 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:07:49 +0300] "GET /uploads/shell.php?cmd=bmV0c3RhdCAtYW50cA== HTTP/1.1" 200 397 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:19:08:28 +0300] "GET /uploads/shell.php?cmd=Y3JvbnRhYiAtbA== HTTP/1.1" 200 896 "curl/7.81.0"
45.155.204.13 - - [20/Nov/2026:13:05:04 +0300] "GET /login.php HTTP/1.1" 200 4137 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:07 +0300] "GET /login.php?id=1 HTTP/1.1" 200 3091 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:08 +0300] "GET /login.php?id=1%27 HTTP/1.1" 500 340 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:12 +0300] "GET /login.php?id=1%22 HTTP/1.1" 500 291 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:16 +0300] "GET /login.php?id=1%20AND%201=1 HTTP/1.1" 500 322 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:20 +0300] "GET /login.php?id=1%20AND%201=2 HTTP/1.1" 404 545 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:23 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,2,3 HTTP/1.1" 404 271 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:26 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,user(),3 HTTP/1.1" 404 237 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:30 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,version(),3 HTTP/1.1" 500 363 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:33 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,table_name,3%20FROM%20information_schema.tables HTTP/1.1" 500 477 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:37 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,column_name,3%20FROM%20information_schema.columns HTTP/1.1" 500 200 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:40 +0300] "GET /login.php?id=-1%20UNION%20SELECT%201,concat(login,0x3a,pass),3%20FROM%20users HTTP/1.1" 500 526 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:42 +0300] "GET /admin HTTP/1.1" 500 351 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:45 +0300] "GET /admin.php HTTP/1.1" 500 567 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:47 +0300] "GET /.env HTTP/1.1" 500 540 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:49 +0300] "GET /.git/config HTTP/1.1" 500 471 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:52 +0300] "GET /wp-login.php HTTP/1.1" 500 492 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:54 +0300] "GET /phpmyadmin HTTP/1.1" 404 267 "sqlmap/1.7.4#stable (https://sqlmap.org)"
45.155.204.13 - - [20/Nov/2026:13:05:56 +0300] "GET /upload.php HTTP/1.1" 200 1474 "sqlmap/1.7.4#stable (https://sqlmap.org)"
```

### Расшифрованный финальный запрос:

```
grep "UNION" data3/access.log.1 | tail -1 | grep -oE '"GET [^"]+"' | sed 's/%20/ /g'
```

```
"GET /login.php?id=-1 UNION SELECT 1,concat(login,0x3a,pass),3 FROM users HTTP/1.1"
```

### Вывод: 

Если 500 на сервере вызывает стандартный ответ-заглушку, то атакующий ничего не узнал, кроме факта наличия таблицы users.
