# context.md — Lab Purple Team Segmentado

> Documento de contexto y plan maestro del laboratorio. Sirve como fuente de verdad para la construcción, la operación y las próximas fases del lab.
> **Fecha de creación:** 2026-07-01 · **Hipervisor:** VirtualBox · **RAM total del host:** 32 GB · **Consumo estimado del lab:** ~23 GB

---

## 1. Objetivo del lab

Evolucionar el lab ofensivo previo (Log4Shell / CVE-2021-44228 sobre Minecraft) hacia una **plataforma de purple team completa**: atacar, detectar, ajustar reglas y volver a atacar evadiendo detección. El ciclo debe cerrarse — cada técnica ofensiva tiene su contraparte de detección en Suricata (red) y Wazuh (endpoint), y cada detección se afina hasta lograr cobertura o hasta que el atacante logre evadirla de forma medible.

**Principios de diseño**

- **Segmentación realista:** pfSense bloquea servidor↔usuario por defecto; solo se abren "puentes" puntuales y justificados. El movimiento lateral debe *encontrar* esos puentes como lo haría un atacante real.
- **Todo tráfico inter-segmento pasa por el firewall:** Suricata ve el 100% del tráfico este-oeste entre subredes.
- **Detección en dos capas:** red (Suricata en pfSense) + endpoint (agentes Wazuh).
- **Reutilización:** se conservan **Ubuntu Server** (beachhead) **y Kali Linux** del lab anterior (Log4Shell). Ambas se reconfiguran de red (subred vieja 192.168.101.0/24 → nuevas subredes segmentadas); no se instalan desde cero.

---

## 2. Topología

```
                          Internet (updates / ISOs)
                                   │
                             ┌─────┴─────┐
                             │   WAN     │  (VirtualBox NAT)
                        ┌────┴───────────┴────┐
                        │       pfSense        │  Firewall + Suricata IDS/IPS
                        │  (4 interfaces NIC)  │
        ┌───────────────┼──────────┬───────────┼────────────────┐
        │ em1           │ em2      │           │ em3            │
   ┌────┴─────┐   ┌─────┴──────────┴─────┐   ┌─┴────────────────┴───┐
   │ ATACANTE │   │       SERVIDORES      │   │       USUARIOS        │
   │10.0.0.0/24│  │     172.16.1.0/24      │   │    192.168.1.0/24     │
   ├──────────┤   ├───────────────────────┤   ├───────────────────────┤
   │ Kali     │   │ Ubuntu Server (beach) │   │ Windows 10            │
   │10.0.0.10 │   │ Windows Server (AD/DNS)│   │ Ubuntu Desktop        │
   │          │   │ Wazuh SIEM (all-in-1) │   │                       │
   └──────────┘   └───────────────────────┘   └───────────────────────┘
```

### 2.1 Mapa de direccionamiento

| Rol / VM | Subred | IP | Gateway | Notas |
|---|---|---|---|---|
| pfSense — WAN | — | DHCP (NAT VBox) | — | Solo salida a Internet para updates |
| pfSense — Atacante (em1) | 10.0.0.0/24 | 10.0.0.1 | — | Gateway del segmento Kali |
| pfSense — Servidores (em2) | 172.16.1.0/24 | 172.16.1.1 | — | Gateway del segmento servidores |
| pfSense — Usuarios (em3) | 192.168.1.0/24 | 192.168.1.1 | — | Gateway del segmento usuarios |
| Kali Linux | 10.0.0.0/24 | 10.0.0.10 | 10.0.0.1 | **Reutilizado** (antes 192.168.101.23) |
| Ubuntu Server (beachhead) | 172.16.1.0/24 | 172.16.1.10 | 172.16.1.1 | **Reutilizado** (antes 192.168.101.10) |
| Windows Server (AD DS / DNS) | 172.16.1.0/24 | 172.16.1.20 | 172.16.1.1 | Domain Controller `lab.local` |
| Wazuh SIEM | 172.16.1.0/24 | 172.16.1.30 | 172.16.1.1 | Manager + Indexer + Dashboard |
| Windows 10 | 192.168.1.0/24 | 192.168.1.20 | 192.168.1.1 | Cliente unido al dominio |
| Ubuntu Desktop | 192.168.1.0/24 | 192.168.1.30 | 192.168.1.1 | Cliente |

> **DNS:** los hosts del segmento servidores y los clientes unidos al dominio usan **172.16.1.20** (Windows Server) como DNS primario. Ese DC reenvía a pfSense (o a 1.1.1.1) para resolución externa. Kali usa el resolver de pfSense/NAT.

### 2.2 Presupuesto de RAM (~23 GB)

Todos los discos en VirtualBox se crean como **VDI dinámico** — el valor de "Disco (techo)" es el máximo; el archivo real solo crece con el uso efectivo (columna "Uso real aprox.").

| VM | vCPU | RAM | Disco (techo) | Uso real aprox. | Notas |
|---|---:|---:|---:|---:|---|
| pfSense | 2 | 2 GB | 12 GB | ~3 GB | Siempre encendida |
| Kali Linux | 2 | 4 GB | — | — | **Reutilizada** (disco ya existente) |
| Ubuntu Server | 2 | 2 GB | — | — | **Reutilizada** (disco ya existente) |
| Windows Server (AD) | 2 | 4 GB | 40 GB | ~18 GB | Mín. real de Server 2022 |
| Wazuh SIEM | 4 | 6 GB | 50 GB | ~15-25 GB | Crece con logs del indexer |
| Windows 11 | 2 | 4 GB | 64 GB | ~22 GB | Win11 exige 64 GB de techo |
| Ubuntu Desktop | 2 | 2 GB | 25 GB | ~10 GB | Cliente |
| **Total nuevo** | | **~18 GB RAM** | **191 GB techo** | **~70-80 GB real** | Kali/Ubuntu no suman disco nuevo |

> **Disco:** aunque la suma de techos da ~191 GB, con VDI dinámico el consumo real arranca en ~70-80 GB y crece lento. El que más engorda con el tiempo es **Wazuh** (logs del indexer) — vigilalo. Si el disco aprieta, se le puede poner límite de retención de logs a Wazuh.
>
> **RAM:** Wazuh (Indexer OpenSearch) es el glotón; 6 GB es el mínimo cómodo. Si el host se ahoga, encendé solo las VMs del escenario del día (no siempre necesitás Ubuntu Desktop + Windows 11 juntos). No hace falta VT-x/AMD-V anidado.

---

## 3. Redes en VirtualBox

VirtualBox no tiene "VLANs" nativas por interfaz como VMware; la segmentación se logra con **Internal Networks** con nombres distintos. Cada Internal Network es un dominio de broadcast aislado — el único punto de contacto entre ellos es pfSense, que tiene una NIC en cada uno.

### 3.1 Redes a crear

| Nombre Internal Network | Subred | VMs conectadas |
|---|---|---|
| `intnet-atacante` | 10.0.0.0/24 | Kali, pfSense(em1) |
| `intnet-servidores` | 172.16.1.0/24 | Ubuntu Server, Windows Server, Wazuh, pfSense(em2) |
| `intnet-usuarios` | 192.168.1.0/24 | Windows 10, Ubuntu Desktop, pfSense(em3) |

### 3.2 Adaptadores de pfSense (orden importa)

En la config de la VM pfSense, definir **4 adaptadores** en este orden (así el instalador los mapea de forma predecible a `em0..em3`):

- **Adaptador 1 → NAT** → `em0` = **WAN** (salida a Internet)
- **Adaptador 2 → Internal Network `intnet-atacante`** → `em1` = LAN atacante
- **Adaptador 3 → Internal Network `intnet-servidores`** → `em2` = OPT1 servidores
- **Adaptador 4 → Internal Network `intnet-usuarios`** → `em3` = OPT2 usuarios

> Para cada adaptador Internal usar **Promiscuous Mode = Allow All** solo si necesitás sniffear; para operación normal no hace falta. Tipo de placa: `Intel PRO/1000 MT` (por defecto) funciona bien con pfSense/FreeBSD.

### 3.3 Regla general de conectividad de VMs

Cada VM (excepto pfSense) lleva **un solo adaptador**, en la Internal Network de su segmento, con IP estática según §2.1 y **gateway = la IP de pfSense en ese segmento**. Sin adaptador NAT en las VMs finales: su única salida es a través de pfSense (así todo el tráfico es inspeccionable).

---

## 4. Plan de instalación paso a paso

Orden recomendado (cada fase deja algo utilizable antes de pasar a la siguiente):

### Fase 0 — Preparación
1. Descargar ISOs (ver §4.1).
2. Crear las 3 Internal Networks (se crean implícitamente al asignarlas a un adaptador; basta con escribir el nombre exacto).
3. Snapshot base de cada VM tras la instalación limpia (antes de configurar), para poder revertir.

### Fase 1 — pfSense (núcleo de la red)
1. Crear VM (FreeBSD 64-bit, 2 GB RAM, **12 GB disco dinámico**), 4 adaptadores según §3.2.
2. Instalar pfSense desde ISO. Asignar interfaces:
   - `em0` → WAN, `em1` → LAN (10.0.0.1/24).
   - Tras el primer arranque, desde la consola opción **2 (Set interface IP)** configurar OPT1 (`em2` = 172.16.1.1/24) y OPT2 (`em3` = 192.168.1.1/24).
3. Habilitar el servidor DHCP **opcional** por segmento (o dejar IPs estáticas; para el lab preferimos estáticas y documentadas).
4. **Reconectar Kali (reutilizada):** cambiar su adaptador a `intnet-atacante`, IP estática 10.0.0.10, gw 10.0.0.1 (antes estaba en 192.168.101.23). No requiere reinstalación.
5. Acceder a la webConfigurator desde Kali (https://10.0.0.1) para el resto de la config → §5.

### Fase 2 — Ubuntu Server (beachhead reutilizado)
1. Reconectar la VM existente a `intnet-servidores`, IP estática 172.16.1.10, gw 172.16.1.1, DNS 172.16.1.20.
2. Verificar que el servicio vulnerable (Minecraft/Log4Shell) sigue disponible para reproducir el compromiso inicial.
3. Administración sin GUI (decisión tomada, simplificada 2026-07-02):
   - **Consola de VirtualBox** = vía principal de administración del server.
   - **SSH por llave** opcional, a futuro, **desde una máquina de la red de usuarios** (Ubuntu Desktop / Windows) — escenario realista: el admin administra los servidores desde su workstation. Ese acceso usuarios→servidores:22 será uno de los **puentes definidos** de la matriz de segmentación (§5.3) y un buen caso de detección (SSH admin legítimo vs. SSH atacante). Las redes internas de VirtualBox están aisladas del host físico, así que WinSCP/SFTP desde el Windows real no aplica.
   - ~~Cockpit~~ descartado (superficie de ataque extra).
   - ~~Host-only / WinSCP desde host físico~~ descartado (complejidad innecesaria; se administra dentro del lab).
4. Instalar agente Wazuh (ver §6.2).

### Fase 3 — Windows Server + Active Directory
1. Crear VM (2 vCPU, 4 GB, **40 GB dinámico**), adaptador en `intnet-servidores`, IP 172.16.1.20, DNS = 127.0.0.1 (se auto-apunta como DC).
2. Instalar Windows Server 2022 (Eval). Renombrar host (p. ej. `DC01`).
3. Instalar rol **AD DS** → promover a Domain Controller del nuevo bosque **`lab.local`**.
4. Confirmar que el DC es también **DNS** del dominio; configurar un **forwarder** hacia pfSense (10-… o 172.16.1.1) para resolución externa.
5. Crear OUs y usuarios de prueba (incl. un usuario "objetivo" con privilegios interesantes para el movimiento lateral).
6. Instalar **Sysmon** (config tipo SwiftOnSecurity) + agente Wazuh (§6.2). Sysmon es clave para telemetría de proceso/red en endpoint.

### Fase 4 — Wazuh SIEM (all-in-one)
1. Crear VM (4 vCPU, 6 GB, **50 GB dinámico**), adaptador en `intnet-servidores`, IP 172.16.1.30.
2. Instalar Ubuntu Server 22.04 LTS como base.
3. Desplegar Wazuh all-in-one (manager + indexer + dashboard) — ver §6.1.
4. Acceder al dashboard en `https://172.16.1.30` y guardar credenciales.

### Fase 5 — Clientes (red de usuarios)
1. **Windows 11** (Eval Enterprise, **64 GB dinámico**): IP 192.168.1.20, DNS 172.16.1.20, unir al dominio `lab.local`. Instalar Sysmon + agente Wazuh.
2. **Ubuntu Desktop** (**25 GB dinámico**): IP 192.168.1.30, gw 192.168.1.1. Instalar agente Wazuh.

### Fase 6 — Validación de base
- Ping/DNS dentro de cada segmento.
- Confirmar reglas de segmentación (§5.3): servidor↔usuario **bloqueado** salvo puentes definidos.
- Confirmar que los 5 agentes reportan en el dashboard de Wazuh.
- Snapshot "lab limpio y funcional" de todas las VMs.

### 4.1 ISOs de evaluación (rutas de obtención)

| Componente | Fuente | Notas |
|---|---|---|
| pfSense CE | pfsense.org/download (Netgate) | Elegir arquitectura AMD64, instalador "ISO Installer" |
| ~~Kali Linux~~ | — | **Ya existe** (reutilizada del lab Log4Shell), no se descarga |
| ~~Ubuntu Server~~ (beachhead) | — | **Ya existe** (reutilizada), solo se reconfigura la red |
| Windows Server 2022 Eval | microsoft.com/evalcenter | 180 días, ISO |
| Windows 10/11 Enterprise Eval | microsoft.com/evalcenter | 90 días, ISO |
| Ubuntu Server 22.04 LTS | ubuntu.com/download/server | Base de Wazuh |
| Ubuntu Desktop 22.04 LTS | ubuntu.com/download/desktop | Cliente |
| Sysmon | learn.microsoft.com/sysinternals | + config SwiftOnSecurity (GitHub) |

> Verificar links/versiones al momento de descargar (cambian con el tiempo). Preferir siempre las fuentes oficiales.

---

## 5. pfSense + Suricata

### 5.1 Config base de pfSense
- webConfigurator por HTTPS, cambiar credenciales por defecto (admin/pfsense).
- **Interfaces:** WAN (NAT), LAN=Atacante, OPT1=Servidores, OPT2=Usuarios, todas habilitadas y con descripción clara.
- **NAT saliente:** automático para que los segmentos internos salgan a Internet por WAN (para updates). Se puede restringir después.
- **DNS Resolver (Unbound):** activo en **modo forwarding** hacia 1.1.1.1 / 8.8.8.8, con **DNSSEC deshabilitado** y una **Access List** que permite 10.0.0.0/24, 172.16.1.0/24 y 192.168.1.0/24. Motivo: la recursión pura + DNSSEC daba SERVFAIL detrás de la NAT de VirtualBox (fragmentación UDP/EDNS). Los clientes de dominio usan el DC, el DC reenvía a pfSense.

### 5.2 Filosofía de reglas
pfSense es **default-deny** en interfaces OPT (a diferencia de LAN que trae un "allow all" inicial que hay que quitar). Estrategia:
1. Quitar/ajustar la regla permisiva por defecto de la interfaz Atacante y Servidores.
2. Escribir reglas explícitas, documentadas, en la **interfaz de origen** del tráfico.
3. Todo lo no permitido cae en el default-deny y **se loguea** (habilitar log en la regla de bloqueo por defecto) → alimenta a Wazuh vía syslog y a Suricata como tráfico observado.

### 5.3 Matriz de segmentación (punto de diseño clave — realista)

Leyenda: ✅ permitido (con regla explícita) · ❌ bloqueado (default-deny, logueado) · 🌉 "puente" puntual permitido para forzar movimiento lateral realista.

| Origen ↓ / Destino → | Atacante | Servidores | Usuarios | WAN |
|---|:--:|:--:|:--:|:--:|
| **Atacante** | — | 🌉 solo puertos del servicio vulnerable (p. ej. Minecraft/25565) | ❌ | ✅ updates |
| **Servidores** | ❌ | ✅ intra-segmento | 🌉 puentes mínimos (ver abajo) | ✅ updates |
| **Usuarios** | ❌ | 🌉 solo servicios de dominio necesarios (DNS/Kerberos/SMB al DC) | — | ✅ updates |

**Puentes definidos (los "caminos" que el atacante debe descubrir):**
- **Atacante → Servidores:** solo el puerto del servicio vulnerable expuesto (el vector de compromiso inicial). Nada más. Cualquier escaneo/otro puerto → default-deny logueado → alerta.
- **Servidores → Usuarios:** por defecto **bloqueado**. Puente candidato a definir más adelante (pendiente): p. ej. permitir que el DC (172.16.1.20) hable con clientes por los puertos legítimos de administración de dominio (Kerberos 88, LDAP 389, SMB 445, DNS 53). Ese será el "puente" que un atacante que comprometió el AD podría abusar para pivotar a la red de usuarios.
- **Usuarios → Servidores:** solo servicios de dominio hacia el DC (DNS 53, Kerberos 88, LDAP 389, SMB 445). Todo lo demás bloqueado.

> **Regla de oro del lab:** cualquier intento de conexión fuera de estos puentes debe (a) ser bloqueado por pfSense y (b) generar alerta en Suricata. Eso es lo que valida que la segmentación "funciona" para el propósito purple team.
>
> **Pendiente explícito:** terminar de definir los puentes Servidores↔Usuarios. Regla práctica: abrir el mínimo que haga el escenario jugable y cerrar el resto. Documentar cada apertura acá con justificación.

### 5.4 Suricata (IDS → IPS)
- Instalar el paquete **Suricata** desde el gestor de paquetes de pfSense.
- **Dónde escuchar:** habilitar Suricata en las interfaces **OPT1 (Servidores)** y **OPT2 (Usuarios)** — y opcionalmente WAN. Escuchar en las interfaces internas es lo que da visibilidad este-oeste del movimiento lateral.
- **Modo:** empezar en **IDS (solo alerta)** para no romper el lab mientras se afinan reglas; pasar interfaces puntuales a **IPS (inline/legacy blocking)** una vez validadas, para el ciclo "bloquear → el atacante evade".
- **Rulesets:** habilitar ET Open (Emerging Threats). Registrarse para obtener oinkcode de Snort/Talos si se quieren reglas VRT.
- **Detecciones ancla del lab:** exploit Log4Shell (JNDI/LDAP callback), escaneos Nmap, enumeración SMB/LDAP, transferencias de herramientas, patrones de C2/reverse shell.
- **Ciclo de afinado:** atacar → ver alerta (o el hueco) → escribir/ajustar regla custom → re-atacar → medir si detecta → intentar evadir (encoding, fragmentación, puertos no estándar, cifrado) → volver a ajustar.

---

## 6. Wazuh SIEM

### 6.1 Despliegue all-in-one
Sobre la VM Ubuntu Server 22.04 (172.16.1.30):
```bash
curl -sO https://packages.wazuh.com/4.x/wazuh-install.sh
sudo bash ./wazuh-install.sh -a
```
El flag `-a` instala **manager + indexer + dashboard** en una sola máquina. Al finalizar imprime las credenciales del usuario `admin` del dashboard (guardarlas). Acceso: `https://172.16.1.30`.

> Verificar la versión/URL vigente del instalador en la doc oficial de Wazuh antes de correrlo. Requiere ~6 GB RAM y varios GB de disco por el indexer (OpenSearch).

### 6.2 Despliegue de agentes
Desde el dashboard: **Agents → Deploy new agent**, elegir SO y pegar el comando generado (incluye la IP del manager 172.16.1.30 y el group). Endpoints a cubrir:

| Endpoint | SO | Telemetría extra |
|---|---|---|
| Ubuntu Server (172.16.1.10) | Linux | auditd, logs de Cockpit/SSH |
| Windows Server / DC (172.16.1.20) | Windows | **Sysmon**, logs de Seguridad AD, PowerShell |
| Windows 10 (192.168.1.20) | Windows | **Sysmon**, PowerShell, logon events |
| Ubuntu Desktop (192.168.1.30) | Linux | auditd |
| (pfSense) | — | enviar syslog de firewall/Suricata a Wazuh vía remote syslog |

> **Puente de gestión Wazuh:** los agentes de la red de usuarios (192.168.1.x) necesitan alcanzar el manager en 172.16.1.30 por **TCP 1514/1515**. Eso es un puente **Usuarios → Servidores** legítimo que hay que permitir explícitamente en pfSense (y tener presente que un atacante podría intentar abusar ese canal — buen escenario de detección).

### 6.3 Detecciones ancla en Wazuh
- **Log4Shell/beachhead:** ejecución de procesos hijos anómalos bajo el servicio Java (Sysmon/auditd), conexiones salientes inusuales.
- **Reconocimiento interno:** ráfagas de conexiones, herramientas de enum en disco (FIM/integrity monitoring).
- **AD / lateral:** eventos 4624/4625/4768/4769 (Kerberos), 4672 (privilegios), creación de servicios, uso de PsExec/WMI, Kerberoasting.
- **Persistencia:** nuevas tareas programadas, claves de Run, usuarios creados.
- Correlacionar alertas de red (Suricata → syslog) con endpoint (Wazuh) para la vista purple team completa.

---

## 7. Kill chain simulada → mapa de detección

| Etapa | Acción ofensiva (Kali) | Ruta de red | Detección esperada |
|---|---|---|---|
| 1. Compromiso inicial | Explotar Log4Shell en Ubuntu Server → reverse shell | Atacante → Servidores (puerto del servicio) | Suricata: patrón JNDI/LDAP · Wazuh: proceso hijo anómalo |
| 2. Foothold / beachhead | Estabilizar shell, recon local, credenciales | local en 172.16.1.10 | Wazuh: FIM, comandos, auditd |
| 3. Recon interno | Descubrir 172.16.1.0/24 (DC, Wazuh, otros) | intra-Servidores | Suricata: escaneo · Wazuh: conexiones anómalas |
| 4. Movimiento lateral | Atacar Windows Server AD (SMB/LDAP/Kerberos) | intra-Servidores | Suricata: enum SMB/LDAP · Wazuh: eventos AD/Kerberos |
| 5. Escalada / dominio | Comprometer credenciales de dominio | en el DC | Wazuh: 4672/4768/4769, Sysmon |
| 6. Pivot a usuarios | Saltar a 192.168.1.0/24 vía puente permitido | Servidores → Usuarios (🌉) | Suricata: tráfico fuera de patrón · pfSense: deny logueado si sale del puente |
| 7. Evasión | Repetir 3–6 evadiendo firmas (encoding, puertos, cifrado, timing) | según etapa | Objetivo: medir qué reglas fallan → afinar |

El **loop purple team** es la fase 7: cada vez que una regla detecta, el equipo rojo intenta evadirla; cada evasión exitosa dispara un ajuste de regla en Suricata/Wazuh. Se documenta qué evasión funcionó y qué ajuste la cerró.

---

## 8. Estado y próximos pasos

**Decisiones ya tomadas**
- Hipervisor: VirtualBox (Internal Networks para segmentar).
- Conservar Ubuntu Server actual como beachhead (no Metasploitable).
- Administración del server sin GUI: SSH por llave + WinSCP/FileZilla (SFTP). Cockpit descartado (2026-07-02).
- Segmentación realista default-deny con puentes puntuales.
- Wazuh all-in-one; ISOs de Windows por ruta de evaluación.
- **Reportes en el marco de OWASP:** todos los reportes del lab (hallazgos, kill chain, ciclo ataque↔detección) se elaboran siguiendo el marco OWASP como referencia metodológica.

**Pendientes (orden sugerido)**
1. [ ] Descargar ISOs (§4.1) y crear snapshots base.
2. [ ] Instalar y configurar pfSense (Fase 1) + interfaces.
3. [ ] Reconectar/validar Ubuntu Server beachhead (Fase 2).
4. [ ] Windows Server + AD `lab.local` (Fase 3) + Sysmon.
5. [ ] Wazuh all-in-one + agentes (Fase 4/§6).
6. [ ] Clientes de red de usuarios (Fase 5).
7. [ ] **Definir puentes Servidores↔Usuarios definitivos** (§5.3) — decisión de diseño pendiente.
8. [ ] Suricata: rulesets, pasar a IPS por interfaz, reglas custom Log4Shell.
9. [ ] Validación de base (Fase 6) + snapshot "lab limpio".
10. [ ] Ejecutar kill chain (§7) y arrancar el loop de afinado.

**Convención:** cada regla de firewall nueva y cada regla de detección custom se anota en este archivo con fecha y justificación, para trazar el ciclo ataque↔detección. Los reportes se estructuran en el **marco de OWASP** (metodología de referencia para hallazgos, clasificación de riesgos y documentación).
