### Результат сортировки логов:

```
     31 45.155.204.13
     30 10.0.0.8
     23 10.0.0.5
     20 172.16.0.20
     14 192.168.1.40
     12 192.168.1.22
      9 192.168.1.15
      1 103.75.190.28

```

### Сколько всего запросов за 3 дня:

```
{ cat data3/access.log data3/access.log.1; zcat data3/access.log.2.gz; } | wc -l
```

```
140
```

### Какой ip лидирует по запросам за весь период:

```
{ cat data3/access.log data3/access.log.1; zcat data3/access.log.2.gz; }   | awk '{print $1}' | sort | uniq -c | sort -rn | head -1
```

```
     31 45.155.204.13
```

### User-Agent:

```
{ cat data3/access.log data3/access.log.1; zcat data3/access.log.2.gz; }   | grep "45.155.204.13" | head -3 | awk '{print $11}' | tr -d '"' | uniq
```

```
Mozilla/5.0
curl/7.81.0
```

