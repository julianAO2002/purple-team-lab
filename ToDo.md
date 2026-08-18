# ToDo.md — Lab Purple Team Segmentado

> Checklist operativa derivada de `context.md`. Marcar `[x]` al completar. Última actualización: 2026-07-22.
> Leyenda: 🔴 crítico/bloqueante · 🟡 importante · 🟢 opcional/mejora · ⏳ pendiente de decisión

---

## 👉 RETOMAR ACÁ (estado al 2026-07-30)

**Hecho y estable:** Fases 0-4 completas. pfSense + Suricata IDS, beachhead (172.16.1.10), DC01 (AD `lab.local`, Sysmon, `svc_sql` kerberoasteable), Wazuh 4.14.6 con 2 agentes activos. Fase 8 iniciada.

**Completado en sesión 2026-07-30:** Compromiso inicial Log4Shell ✅. Reverse shell en beachhead como `admin` ✅. Recon interno + pivot Chisel SOCKS5 ✅. Dominio `lab.local` descubierto, usuarios `jperez` y `svc_sql` confirmados ✅.

**BLOQUEANTE ACTUAL:** Sin credenciales de dominio → no se puede hacer Kerberoasting de `svc_sql`. Opciones: password spraying contra `jperez`, o montar Fase 5 (clientes) para captura NTLM con Responder.

**PRÓXIMO PASO:** Password spraying contra `jperez` con `impacket-GetUserSPNs` o `crackmapexec`, o avanzar Fase 5 para Responder.

**Orden de encendido siempre:** pfSense primero, después el resto. No prender todas las VMs a la vez.

---

## Fase 0 — Preparación
- [x] 🔴 Descargar ISOs — **COMPLETO (2026-07-01)**:
  - [x] pfSense CE (AMD64, ISO Installer)
  - [x] ~~Kali Linux~~ — ya existe (reutilizada del lab Log4Shell)
  - [x] ~~Ubuntu Server (beachhead)~~ — ya existe (reutilizada)
  - [x] Windows Server 2022 Eval (180 días)
  - [x] Windows 11 Enterprise Eval (90 días)
  - [x] Ubuntu Server LTS (base de Wazuh — VM **nueva**, aparte del beachhead)
  - [x] Ubuntu Desktop LTS
  - [x] Sysmon + config SwiftOnSecurity
- [ ] 🔴 Crear las 3 Internal Networks: `intnet-atacante`, `intnet-servidores`, `intnet-usuarios`
- [ ] 🟡 Confirmar presupuesto de RAM (~24 GB) y dejar ~8 GB al host

---

## Fase 1 — pfSense (núcleo) ✅ COMPLETA (2026-07-02)
- [x] 🔴 Crear VM pfSense (FreeBSD 64-bit, 2 GB, 12 GB dinámico, 4 adaptadores)
  - [x] Adaptador 1 → NAT (WAN / em0)
  - [x] Adaptador 2 → `intnet-atacante` (em1)
  - [x] Adaptador 3 → `intnet-servidores` (em2)
  - [x] Adaptador 4 → `intnet-usuarios` (em3)
- [x] 🔴 Instalar pfSense (ZFS stripe, 1 disco) y asignar interfaces (WAN=em0, LAN=em1)
- [x] 🔴 Configurar IPs de interfaz: LAN 10.0.0.1, OPT1 172.16.1.1, OPT2 192.168.1.1 (corregido de typo 198.x)
- [x] 🔴 Reconectar Kali (reutilizada) a `intnet-atacante`, IP 10.0.0.10, gw 10.0.0.1 — sin reinstalar
- [x] 🟡 Acceder a webConfigurator desde Kali (https://10.0.0.1), wizard hecho, contraseña cambiada
- [x] 🟡 DNS Resolver: modo **forwarding** a 1.1.1.1/8.8.8.8 + DNSSEC off + Access List (10/172.16/192.168) — recursión pura daba SERVFAIL tras NAT de VBox
- [x] 🟡 Verificado: Kali resuelve DNS y sale a internet vía pfSense (curl HTTP/2 200)
- [ ] 🟢 Snapshot "pfSense base + DNS ok" ← **hacelo ahora antes de seguir**
- [ ] 🟡 (mejora futura) Red/host de gestión dedicada + regla que bloquee gestión desde red atacante

---

## Fase 2 — Ubuntu Server (beachhead reutilizado) ✅ COMPLETA (2026-07-02)
- [x] 🔴 Reconectar VM a `intnet-servidores` (IP 172.16.1.10/24, gw .1, netplan) — Ubuntu 24.04.3, iface enp0s3
- [x] 🔴 Regla temporal pfSense OPT1: pass OPT1 subnets → any (bootstrap; reemplazar en Fase 6). Verificado: ping gw + curl HTTP/2 200
- [x] 🔧 Arreglado .bashrc (`PATH_` → `PATH=`) — leftover del lab Log4Shell
- [x] 🔴 Servicio vulnerable Minecraft/Log4Shell presente (queda apagado; se levanta en fase de ataque)
- [x] 🟡 Administración sin GUI definida: consola de VirtualBox. Cockpit/host-only/WinSCP descartados.
  - [ ] (futuro) SSH por llave desde una máquina de la **red de usuarios** = puente usuarios→servidores:22 (§5.3), caso de detección
- [ ] 🟡 Instalar agente Wazuh (tras Fase 4)
- [ ] 🟢 Snapshot "beachhead listo" ← recomendado antes de Fase 3

---

## Fase 3 — Windows Server + Active Directory ✅ COMPLETA (2026-07-03)
- [x] 🔴 Crear VM (2 vCPU, 4 GB, 40 GB dinámico) en `intnet-servidores` (IP 172.16.1.20)
- [x] 🔴 Instalar Windows Server 2022 Eval **Desktop Experience** (reinstalado; primer intento fue Server Core), renombrar host DC01
- [x] 🔴 IP estática 172.16.1.20/24, gw 172.16.1.1, DNS 127.0.0.1 (self)
- [x] 🔴 Rol AD DS instalado → promovido a DC del bosque `lab.local` (DSRM password anotada)
- [x] 🔴 DC como DNS + forwarders 172.16.1.1 y 1.1.1.1. Ojo: hubo que `Restart-Service DNS` para que tomara los forwarders. Verificado: resuelve interno y externo.
- [x] ⚠️ pfSense Domain Override (`lab.local` → 172.16.1.20): **descartado** — las máquinas del dominio usan DC01 como DNS, no pfSense, así que la colisión no se dispara. Revisar solo si un host que usa pfSense como DNS necesita resolver `lab.local` (fix de 2 min).
- [x] 🟡 OUs `Lab-Usuarios` y `Lab-Servidores`; usuarios `jperez` (normal) y `svc_sql` (cuenta servicio). svc_sql con SPN `MSSQLSvc/DC01.lab.local:1433` + miembro de Domain Admins + password débil `Verano2024` → objetivo de Kerberoasting (crackeo = dominio comprometido)
- [x] 🟡 Sysmon v15.21 instalado en DC01 con config SwiftOnSecurity (schema 4.91). Servicio + SysmonDrv corriendo.
- [ ] 🟡 Instalar agente Wazuh (tras Fase 4)
- [x] 🟢 Snapshot "DC01 - AD listo"

---

## Fase 4 — Wazuh SIEM (all-in-one) ✅ COMPLETA (2026-07-22)
- [x] 🔴 Crear VM (4 vCPU, 6 GB, 50 GB dinámico) en `intnet-servidores` (IP 172.16.1.30 estática vía netplan)
- [x] 🔴 Instalar Ubuntu Server + internet OK (OpenSSH pendiente: `apt install openssh-server`)
- [x] 🔴 Wazuh 4.14.6 all-in-one instalado (`wazuh-install.sh -a -i`). Credenciales en `wazuh-credentials.txt`. Peleas resueltas: URL versionada (4.14 no 4.x), RAM→8GB, disco LVM extendido (lvextend +100%FREE), apt clean (deb corrupto), matar procesos zombis por PID (NO usar `pkill -f wazuh`: el usuario se llama wazuh).
- [x] 🔴 Dashboard accesible (https://172.16.1.30) desde Edge de DC01 — login admin OK
- [x] ⚠️ RESUELTO soft lockups / RCU stalls: NO era RAM. Causa = **Interfaz de paravirtualización de VirtualBox** mal seteada. Fix: System → Aceleración → Paravirtualización = **KVM**. También RAM subida a 12 GB. Host sano (i5-10400, SSD). VM Wazuh corre Ubuntu 26.04 (Wazuh no lo lista oficialmente pero anda estable con KVM). Los 3 servicios active(running), estables.
- [x] 🔴 Agente Wazuh en DC01 (Windows, MSI, WAZUH_MANAGER=172.16.1.30) — servicio WazuhSvc Running. Ojo: correr el comando en PowerShell (admin), no en CMD.
- [x] 🔴 Agente Wazuh en Ubuntu Server beachhead (172.16.1.10) — vía repo apt (`.deb` directo daba AccessDenied). Trampas: tipear URLs a mano (el pegado parte las líneas en la consola VBox); el placeholder `MANAGER_IP` en ossec.conf no se sustituyó → corregido con `sed s/MANAGER_IP/172.16.1.30/`. Servicio active.
- [ ] 🟡 Permitir en pfSense el puente Wazuh: agentes de usuarios → 172.16.1.30 TCP 1514/1515
- [ ] 🟢 Snapshot "SIEM operativo"

---

## Fase 5 — Clientes (red de usuarios) ⏸️ POSPUESTA (2026-07-22)
> Win10 existente es **Home** → no se une al dominio. Usar el ISO Win11 Enterprise Eval (ya descargado). VM Win11 no arrancaba (pantalla negra: revisar EFI + boot desde ISO). Se retoma más adelante; el lateral beachhead→DC01/AD no la necesita.
- [ ] 🔴 Windows 10 Eval: IP 192.168.1.20, DNS 172.16.1.20, unir a `lab.local`
  - [ ] Instalar Sysmon + agente Wazuh
- [ ] 🔴 Ubuntu Desktop: IP 192.168.1.30, gw 192.168.1.1
  - [ ] Instalar agente Wazuh
- [ ] 🟢 Snapshot "clientes listos"

---

## Fase 6 — Segmentación y detección
- [ ] 🔴 Ajustar reglas pfSense (default-deny + puentes, §5.3 de context.md):
  - [ ] Atacante → Servidores: solo puerto del servicio vulnerable
  - [ ] Usuarios → Servidores: solo DNS/Kerberos/LDAP/SMB al DC
  - [ ] ⏳ **Definir puentes Servidores↔Usuarios definitivos** (decisión pendiente)
  - [ ] Habilitar log en la regla de bloqueo por defecto
- [x] 🔴 Suricata instalado en pfSense
  - [x] Habilitado en OPT1 (Servidores) — running. (OPT2 usuarios pendiente)
  - [x] Modo IDS (Block Offenders destildado) + Send Alerts to System Log
  - [x] Ruleset ET Open descargado + categorías asignadas (exploit, web_server, scan, trojan, etc.)
- [ ] 🟡 Enviar syslog de pfSense/Suricata a Wazuh
- [ ] 🟡 Verificar que los 5 agentes reportan en el dashboard

---

## Fase 7 — Validación de base
- [ ] 🔴 Probar conectividad y DNS dentro de cada segmento
- [ ] 🔴 Confirmar servidor↔usuario bloqueado salvo puentes (test de deny logueado)
- [ ] 🟡 Confirmar detecciones ancla mínimas (escaneo Nmap dispara alerta Suricata)
- [ ] 🔴 Snapshot "lab limpio y funcional" de TODAS las VMs

---

## Fase 8 — Ejecución purple team (loop)
- [x] 🔴 Reproducir compromiso inicial Log4Shell (Kali → Ubuntu Server) — **COMPLETO (2026-07-30)**
  - [x] Payload JNDI via chat Minecraft (protocolo 757, compresión manejada en script)
  - [x] marshalsec LDAP → HTTP → Exploit.class → reverse shell en nc:4444
  - [x] Shell como `admin` en 172.16.1.10 confirmada
- [x] 🟡 Recon interno de 172.16.1.0/24 — **COMPLETO (2026-07-30)**
  - [x] Scan bash /dev/tcp sin root ni nmap → pfSense (80/443), DC01 (135/389/445), Wazuh (443)
  - [x] Pivot Chisel SOCKS5 (beachhead → Kali:8888 → proxychains → DC01)
  - [x] Dominio descubierto via LDAP rootDSE anónimo: `lab.local`
  - [x] Usuarios válidos confirmados: `jperez`, `svc_sql` (via AS-REP Roasting fallido)
  - [x] LDAP anónimo bloqueado, RPC null session bloqueada, AS-REP Roasting no aplica
- [ ] 🟡 Obtener credenciales de dominio (bloqueante para Kerberoasting)
  - [ ] Password spraying contra `jperez`
  - [ ] ⏳ O esperar Fase 5 (clientes) → Responder para captura NTLM
- [ ] 🟡 Kerberoasting de `svc_sql` (requiere credenciales de dominio)
  - [ ] `impacket-GetUserSPNs lab.local/<user>:<pass> -dc-ip 172.16.1.20`
  - [ ] Crackear hash TGS con hashcat modo 13100 → `Verano2024`
- [ ] 🟡 Movimiento lateral hacia Windows Server AD (post-Kerberoasting)
- [ ] 🟡 Pivot a red de usuarios vía puente permitido
- [ ] 🟡 Verificar cada etapa contra su detección esperada (§7 de context.md)
- [ ] 🔴 Loop de afinado: atacar → detectar → ajustar regla → re-atacar → evadir → ajustar
  - [ ] Escribir regla Suricata para detectar `${jndi:` en tráfico TCP/25565
  - [ ] Escribir regla para reverse shell en puertos no estándar (4444)
  - [ ] Verificar alertas Wazuh del beachhead (proceso hijo de JVM)
- [ ] 🟢 Documentar cada regla nueva y cada evasión en `context.md` con fecha y justificación

---

## Plan B / decisiones pendientes de Wazuh
- [ ] ⚠️ **Si Wazuh sigue con soft lockups** (26.04 no soportado): reinstalar la VM con **Ubuntu Server 22.04 LTS** (releases.ubuntu.com/22.04, "usar todo el disco" al particionar LVM). SO ideal soportado por Wazuh, sin RCU stalls en VBox. Trampas ya conocidas: URL `4.14`, disco LVM completo, `apt clean`, RAM 8GB, paravirt KVM. Por ahora se sigue en 26.04 mientras aguante.

## Mejoras futuras (no urgentes)
- [ ] 🟢 Enriquecer el Ubuntu Server beachhead con servicios legítimos (web interno, DB, recurso compartido) para más realismo/superficie/tráfico. NO reemplazar por Metasploitable (decisión tomada). Hacer cuando el lab ya funcione end-to-end.

## Decisiones pendientes
- [ ] ⏳ **Puentes Servidores↔Usuarios**: qué puertos/hosts exactos permitir (§5.3)
- [ ] ⏳ Qué interfaces pasar de IDS a IPS y cuándo
- [ ] ⏳ Reglas Suricata custom prioritarias (Log4Shell JNDI, Kerberoasting, C2)
