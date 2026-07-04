# Alibaba Cloud Deployment

This project can run on an Alibaba Cloud ECS instance without depending on the local development PC.

## What runs on the ECS

- Backend API on `:8080`
- MySQL in Docker, published only to `127.0.0.1:3306`
- Redis in Docker, published only to `127.0.0.1:6379`

## What the phone should use

Set the Flutter app backend base URL to the ECS public IP or domain:

```env
AUTH_BASE_URL=http://47.95.242.29:8080
DEMO_MODE=false
```

If you later attach a domain and HTTPS, use that HTTPS URL instead.

## Files added for deployment

- `backend/Dockerfile`
- `backend/docker-compose.prod.yml`
- `backend/.env.production.example`

## ECS prerequisites

1. Install Docker and Docker Compose on the ECS instance.
2. Open security-group inbound access for port `8080`.
3. Prepare the production env file:

```bash
cp .env.production.example .env.production
```

Then fill in real secrets, especially:

- `JWT_SECRET`
- `MYSQL_ROOT_PASSWORD`
- `MYSQL_PASSWORD`
- `ALIYUN_ACCESS_KEY_ID`
- `ALIYUN_ACCESS_KEY_SECRET`
- `ALIYUN_SMS_SIGN_NAME`
- `ALIYUN_SMS_TEMPLATE_CODE`

## Start on ECS

From `backend/`:

```bash
docker compose --env-file .env.production -f docker-compose.prod.yml up -d --build
```

If you run the backend as a host systemd service instead of a Docker container, keep
`MYSQL_DSN` and `REDIS_ADDR` pointing at `127.0.0.1` so the host process can reach the
Docker-published ports.

## Health check

```bash
curl http://47.95.242.29:8080/healthz
```

Expected response:

```json
{"ok":true}
```

## Notes

- Keep `TRUSTED_PROXIES=none` unless you put the app behind a reverse proxy.
- The mobile app should not use `127.0.0.1` in non-demo mode if you want to reach the ECS.
- For SMS login to work, use `SMS_MODE=aliyun` and provide valid Aliyun credentials.
