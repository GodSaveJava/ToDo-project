# Alibaba Cloud Deployment

This project can run on an Alibaba Cloud ECS instance without depending on the local development PC.

## What runs on the ECS

- Backend API on an internal `:8080` listener
- TLS reverse proxy on public `:443`
- MySQL in Docker, published only to `127.0.0.1:3306`
- Redis in Docker, published only to `127.0.0.1:6379`

## What the phone should use

Set the Flutter app backend base URL to the HTTPS domain handled by the reverse proxy:

```env
AUTH_BASE_URL=https://api.example.com
DEMO_MODE=false
```

Do not point shared demo or production phones at a public naked `http://<host>:8080`
backend. Keep `:8080` private/internal and expose HTTPS through Nginx, Caddy, or a
managed load balancer.

## Files added for deployment

- `backend/Dockerfile`
- `backend/docker-compose.prod.yml`
- `backend/.env.production.example`

## ECS prerequisites

1. Install Docker and Docker Compose on the ECS instance.
2. Open security-group inbound access for `443` and, if needed, `80` for ACME HTTP validation.
   Do not expose `8080` publicly unless this is a short-lived private diagnostic.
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
curl https://api.example.com/healthz
```

Expected response:

```json
{"ok":true}
```

## Notes

- Keep `TRUSTED_PROXIES=none` unless you put the app behind a reverse proxy.
- The mobile app should not use `127.0.0.1` in non-demo mode if you want to reach the ECS.
- For SMS login to work, use `SMS_MODE=aliyun` and provide valid Aliyun credentials.
