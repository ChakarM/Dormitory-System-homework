# Общежитие

Общежитие принимает заявки жильцов на ремонт в комнатах.

Автор: Меджидова Чакыр Сурхаевна, группа ЗП2.24

## Состав системы
- gateway — nginx, единственный вход :8080
- tenants-service — жильцы, CRUD
- maintenance-requests-service — заявки на ремонт, CRUD, кэш Redis, вызывает другие сервисы
- notify-service — уведомления в лог
- PostgreSQL 16 (volume db data), Redis 7

## Запуск
cp .env.example .env   
docker compose up -d --build
docker compose ps

## Проверка
curl http://localhost:8080/api/tenants
curl http://localhost:8080/api/maintenance-requests
curl http://localhost:8080/api/notifications
./scripts/check.sh

## Документация
Схемы C4 — docs/architecture.md, картинки — docs/*.png, конфликт — git-conflict.md.
Образы: ЛОГИН/dormitory-tenants:1.0, ЛОГИН/dormitory-maintenance-requests:1.0, ЛОГИН/dormitory-notify:1.0
