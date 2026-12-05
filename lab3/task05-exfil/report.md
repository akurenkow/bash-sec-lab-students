### Объем эксфильтрации:

```
grep "DPT=8080" data3/firewall.log \
  | grep -oE 'LEN=[0-9]+' | cut -d= -f2 \
  | awk '{s+=$1} END {print s " байт ≈ " s/1024 " КБ"}'
```

```
286184 байт ≈ 279.477 КБ
```

### PID процесса-маячка:

```
cat data3/netstat.txt | grep "4444" | awk '{print $7}'
```

```
5123/bash
```

### Внешний адрес атакующего:

```
cat data3/netstat.txt | grep "4444" | awk '{print $5}'
```

```
203.0.113.50:4444
```

### Комментарий по атакующим IP:

Результаты по веб-шеллу и открытому ssh соединению указывают на адрес `103.75.190.28`.

```
cat data3/auth.log | grep "103.75.190.28"
```

```
Nov 20 23:38:20 server sshd[4406]: Failed password for www-data from 103.75.190.28 port 51303 ssh2
Nov 20 23:39:10 server sshd[4409]: Failed password for backup from 103.75.190.28 port 51345 ssh2
Nov 20 23:40:22 server sshd[4415]: Failed password for deploy from 103.75.190.28 port 51064 ssh2
Nov 20 23:41:29 server sshd[4416]: Failed password for deploy from 103.75.190.28 port 51015 ssh2
Nov 20 23:42:16 server sshd[4423]: Failed password for deploy from 103.75.190.28 port 51758 ssh2
Nov 20 23:43:16 server sshd[4424]: Failed password for deploy from 103.75.190.28 port 51555 ssh2
Nov 20 23:47:03 server sshd[4490]: Accepted password for deploy from 103.75.190.28 port 51443 ssh2
Nov 21 00:57:55 server sshd[4712]: Accepted password for support from 103.75.190.28 port 52210 ssh2
```

```
cat data3/access.log  | grep "shell" | grep "103.75.190.28"
```

```
103.75.190.28 - - [21/Nov/2026:00:58:41 +0300] "GET /uploads/shell.php?cmd=aWQ= HTTP/1.1" 200 74 "curl/7.81.0"
```

Результаты по маячку указывают на адрес `203.0.113.50`

```
grep -oE 'DST=[0-9.]+' data3/firewall.log | sort | uniq -c | sort -rn
```

```
     46 DST=203.0.113.50
      8 DST=10.0.0.5

```
