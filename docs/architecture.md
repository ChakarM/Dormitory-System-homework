# Архитектура: Общежитие

## 1. Что делает система
Общежитие принимает заявки жильцов на ремонт в комнатах.

**Основной сценарий:** жилец создаёт запись «заявка на ремонт» → Gateway передаёт запрос в maintenance-requests-service → сервис проверяет жилец в tenants-service, сохраняет запись в PostgreSQL и отправляет уведомление.

## 2. C4 Level 1 – Context
```mermaid
C4Context
  title Уровень 1. Context – Общежитие
  Person(user, "Жилец", "Пользуется системой через браузер или приложение")
  System(sys, "Общежитие", "Общежитие принимает заявки жильцов на ремонт в комнатах.")
  System_Ext(ext, "Служба мастеров", "Внешняя система для уведомлений")
  Rel(user, sys, "Создаёт и просматривает: заявки на ремонт", "HTTPS")
  Rel(sys, ext, "Отправляет уведомления", "HTTPS")
  UpdateLayoutConfig(\(c4ShapeInRow="3", \)c4BoundaryInRow="1")
```

## 3. C4 Level 2 – Container
```mermaid
C4Container
  title Уровень 2. Container – Общежитие
  Person(user, "Жилец")
  System_Boundary(sys, "Общежитие") {
    Container(gw, "API Gateway", "nginx 1.27", "Единая точка входа: маршруты, лимит, балансировка")
    Container(people, "tenants-service", "Java 21, Spring Boot", "Жильцы: CRUD")
    Container(main, "maintenance-requests-service", "Spring Boot, 2 экземпляра", "Заявки на ремонт: CRUD, кэш")
    Container(notify, "notify-service", "Java 21, Spring Boot", "Уведомления, пишет в лог")
    ContainerDb(db, "PostgreSQL", "postgres:16", "Таблицы tenants и maintenance_requests")
    ContainerDb(cache, "Redis", "redis:7", "Кэш списка, TTL 30 с")
  }
  System_Ext(ext, "Служба мастеров")
  Rel(user, gw, "Запросы", "HTTP :8080")
  Rel(gw, people, "/api/tenants", "HTTP :8080")
  Rel(gw, main, "/api/maintenance-requests", "HTTP :8080")
  Rel(main, people, "Проверяет, что жилец существует", "HTTP :8080")
  Rel(main, notify, "POST /notify", "HTTP :8080")
  Rel(people, db, "SQL", "TCP :5432")
  Rel(main, db, "SQL", "TCP :5432")
  Rel(main, cache, "GET / SET", "TCP :6379")
  Rel(notify, ext, "Уведомление (имитация)", "HTTPS")
  UpdateLayoutConfig(\(c4ShapeInRow="3", \)c4BoundaryInRow="1")
```

## 4. C4 Level 3 – Component
```mermaid
C4Component
  title Уровень 3. Component – maintenance-requests-service
  Container(gw, "API Gateway", "nginx")
  Container_Boundary(api, "maintenance-requests-service") {
    Component(ctrl, "MaintenanceRequestController", "Spring Web", "Маршруты /health и /maintenance-requests")
    Component(jdbc, "JdbcTemplate", "Spring JDBC", "SQL-запросы к таблице")
    Component(cachec, "StringRedisTemplate", "Spring Data Redis", "Кэш списка")
    Component(client, "RestClient", "Spring Web", "Вызовы других сервисов")
  }
  ContainerDb(db, "PostgreSQL", "postgres:16")
  ContainerDb(cache, "Redis", "redis:7")
  Container(people, "tenants-service", "Spring Boot")
  Container(notify, "notify-service", "Spring Boot")
  Rel(gw, ctrl, "HTTP")
  Rel(ctrl, jdbc, "Читает и пишет")
  Rel(ctrl, cachec, "Проверяет кэш")
  Rel(ctrl, client, "Вызывает")
  Rel(jdbc, db, "SQL")
  Rel(cachec, cache, "GET / SET")
  Rel(client, people, "GET /tenants/id")
  Rel(client, notify, "POST /notify")
  UpdateLayoutConfig(\(c4ShapeInRow="3", \)c4BoundaryInRow="1")
```

## 5. Путь запроса
```mermaid
sequenceDiagram
  actor U as Жилец
  participant G as Gateway (nginx)
  participant M as maintenance-requests-service
  participant P as tenants-service
  participant D as PostgreSQL
  participant R as Redis
  participant N as notify-service
  U->>G: POST /api/maintenance-requests
  G->>M: POST /maintenance-requests
  M->>P: GET /tenants/1
  P-->>M: 200 (найден)
  M->>D: INSERT INTO maintenance_requests
  M->>R: DEL кэш списка
  M->>N: POST /notify
  M-->>G: 201 Created
  G-->>U: 201 + JSON
```
## 6. Роли компонентов

| Компонент | Технология | Роль |
|---|---|---|
| API Gateway | nginx 1.27 | единая точка входа :8080, маршруты, лимит, балансировка |
| tenants-service | Java 21, Spring Boot | управление данными о жильцах (создание, просмотр, изменение, удаление) и проверка их существования |
| maintenance-requests-service | Java 21, Spring Boot (2 экземпляра) | приём и обработка заявок на ремонт, работа с кэшем и вызов других сервисов |
| notify-service | Java 21, Spring Boot | приём запросов на уведомления и запись информации об отправке в лог (имитация) |
| PostgreSQL | postgres:16 | основная база данных для надёжного хранения таблиц с жильцами и заявками |
| Redis | redis:7-alpine | быстрое временное хранилище (кэш) для списка заявок на 30 секунд |

## 7. Почему Redis
В системе «Общежитие» жильцы и сотрудники гораздо чаще просматривают общий список заявок на ремонт, чем создают или обновляют их. Кэш в Redis позволяет отдавать этот список из быстрой оперативной памяти, не нагружая каждый раз основную базу данных PostgreSQL. Благодаря этому страницы открываются быстрее, а при появлении новой заявки старый кэш сразу удаляется, чтобы данные оставались актуальными.

## 8. Безопасность
1. **Ограничение частоты запросов (Rate Limiting в nginx)** — защищает систему от перегрузки и спама, не давая одному пользователю отправлять слишком много запросов подряд.
2. **Изоляция внутренней сети** — базы данных (PostgreSQL, Redis) и микросервисы закрыты от прямого доступа из интернета, попасть в них можно только через API Gateway.
3. **Хранение паролей в секретах / переменных окружения** — пароли от баз данных и ключи не записаны прямо в коде, поэтому не утекут в репозиторий Git.
4. **Проверка входных данных (валидация)** — сервисы проверяют, что жилец действительно существует и данные заполнены правильно, отсекая некорректные или вредоносные запросы.
5. **Запуск контейнеров от обычного пользователя (non-root)** — даже если злоумышленник взломает один из сервисов, он не получит права администратора внутри контейнера и на сервере.


