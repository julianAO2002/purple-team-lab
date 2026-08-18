# Lab Purple Team Segmentado — Resumen

Plataforma de laboratorio para practicar el ciclo completo de **purple team**: atacar, detectar, afinar reglas y volver a atacar evadiendo la detección. Evoluciona un lab ofensivo previo (Log4Shell / CVE-2021-44228 sobre Minecraft) hacia un entorno con segmentación de red realista y detección en dos capas.

## Idea central

Cada técnica ofensiva tiene su contraparte de detección. El equipo rojo ataca, el azul detecta y afina las reglas, el rojo intenta evadir, y el azul vuelve a ajustar. Se documenta qué evasión funcionó y qué ajuste la cerró.

## Arquitectura

Montado en **VirtualBox**. Un firewall **pfSense** con **Suricata** (IDS/IPS) tiene una interfaz en cada segmento, de modo que **todo el tráfico entre subredes es inspeccionable**. La red se divide en tres segmentos aislados:

| Segmento | Subred | Máquinas |
|---|---|---|
| Atacante | 10.0.0.0/24 | Kali Linux |
| Servidores | 172.16.1.0/24 | Ubuntu Server (beachhead), Windows Server (AD / DNS, dominio `lab.local`), Wazuh SIEM |
| Usuarios | 192.168.1.0/24 | Windows 11, Ubuntu Desktop |

**Segmentación realista:** todo bloqueado por defecto (default-deny), con "puentes" puntuales y justificados que el atacante debe *descubrir*, como en un movimiento lateral real. Cualquier conexión fuera de esos puentes se bloquea y genera alerta.

## Detección en dos capas

- **Red:** Suricata en pfSense observa el 100% del tráfico este-oeste (escaneos, exploits, enumeración, C2).
- **Endpoint:** agentes **Wazuh** (SIEM) + **Sysmon** en cada host, para telemetría de procesos, eventos de Active Directory / Kerberos, persistencia y credenciales.

## Kill chain que se simula

Compromiso inicial (Log4Shell) → foothold en el servidor → reconocimiento interno → movimiento lateral contra el Active Directory → escalada de privilegios → pivote a la red de usuarios → **evasión** (repetir las etapas esquivando firmas para medir qué reglas fallan y afinarlas).

## Metodología de reportes

Los hallazgos se documentan en el **marco de OWASP**: clasificación por categorías (OWASP Top 10), calificación de riesgo por probabilidad × impacto (OWASP Risk Rating) y estructura de pruebas reproducible.

## Estado

Diseño y plan maestro completos y documentados. La construcción está por arrancar: montar pfSense, reconectar las máquinas reutilizadas (Kali y Ubuntu Server), desplegar Windows Server + AD, Wazuh y los clientes, y luego ejecutar la kill chain para iniciar el loop de afinado.
