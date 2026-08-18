# Purple Team Lab

Laboratorio de ciberseguridad para practicar el ciclo completo de **purple team**: atacar, detectar, ajustar reglas y volver a atacar evadiendo la detección.

## Arquitectura

Montado en **VirtualBox** con tres segmentos de red aislados, un firewall **pfSense + Suricata** como IDS/IPS en el centro, y **Wazuh** como SIEM con agentes en cada endpoint.

```
Internet
   │
[pfSense + Suricata]
   ├── 10.0.0.0/24      ATACANTE    → Kali Linux
   ├── 172.16.1.0/24    SERVIDORES  → Ubuntu Server (beachhead), DC01 (AD), Wazuh
   └── 192.168.1.0/24   USUARIOS    → Windows 11, Ubuntu Desktop
```

## Kill chain simulada

```
Log4Shell (CVE-2021-44228)
    ↓
Foothold en Ubuntu Server
    ↓
Recon interno (bash /dev/tcp, chisel SOCKS5)
    ↓
Enumeración AD (LDAP, Kerberoasting)
    ↓
Movimiento lateral → DC01
    ↓
Escalada → Domain Admin (svc_sql)
    ↓
Pivot a red de usuarios
    ↓
Loop: evadir → ajustar reglas → evadir
```

## Detección en dos capas

- **Red:** Suricata en pfSense — ve el 100% del tráfico este-oeste entre segmentos
- **Endpoint:** Wazuh + Sysmon en cada host

## Estado actual

| Fase | Descripción | Estado |
|------|-------------|--------|
| 0-3 | Infraestructura base (pfSense, beachhead, DC01) | ✅ Completa |
| 4 | Wazuh SIEM | ✅ Completa |
| 5 | Clientes (red usuarios) | ⏳ En curso |
| 6 | Segmentación y detección (reglas pfSense + Suricata) | 🔧 Parcial |
| 8 | Ejecución purple team | 🔴 En curso |

**Progreso Fase 8:** Log4Shell → foothold → recon → pivot SOCKS5 → enumeración AD. Pendiente: credenciales de dominio → Kerberoasting → movimiento lateral.

## Estructura del repo

```
docs/               → Documentación, plan maestro y logs de sesión
herramientas/       → Scripts de exploit y recon
deteccion/          → Reglas Suricata custom
evidencia/          → Screenshots de cada fase
ToDo.md             → Checklist operativo del lab
```

## Tecnologías

`VirtualBox` `pfSense` `Suricata` `Wazuh` `Kali Linux` `Impacket` `Chisel` `Active Directory` `Log4Shell` `Kerberoasting`
