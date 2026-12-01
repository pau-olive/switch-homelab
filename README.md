<p align="center"><img src="docs/cover.png" alt="Switch homelab" width="100%"></p>

# Switch homelab

Lo que monté en un servidor Linux de casa para la Nintendo Switch: instalar copias de seguridad propias por red,
jugar online en modo LAN a través de internet y mantener la SD, más el diagnóstico de un cuelgue de Vulkan en un
proyecto de recompilación.

[![Licencia](https://img.shields.io/badge/licencia-MIT%20%2F%20GPL--3.0%20(parches%20de%20nut)-blue)](#licencia)
[![Shell](https://img.shields.io/badge/Bash-Docker%20Compose-informational)](#tecnologías)
[![Estado](https://img.shields.io/badge/estado-en%20uso-brightgreen)](#estado-y-siguientes-pasos)

> Aquí solo hay configuración, scripts y parches propios. **No incluye juegos, claves, firmware, payloads ni
> binarios de terceros**: los programas ajenos (nut, switch-lan-play, ldn_mitm) se descargan de sus repositorios
> oficiales. Úsalo solo con copias de seguridad de juegos que tengas.

## Qué hace

- **Servidor Nut con login** ([nut-docker/](nut-docker/)): [blawar/nut](https://github.com/blawar/nut) en Docker,
  sin interfaz gráfica, sirviendo la biblioteca en solo lectura a Tinfoil/DBI. Un parche propio activa la
  autenticación HTTP Basic por variables de entorno (en el original estaba comentada) con comparación en tiempo
  constante.
- **Índice HTTP para DBI** ([dbi-nginx/](dbi-nginx/)): nginx con `autoindex_format json`, que es lo que entiende el
  instalador DBI para navegar e instalar por red, protegido con `.htpasswd` creado sin `apache2-utils`.
- **Juego online por LAN emulada** ([lan-play/](lan-play/)): cliente de
  [switch-lan-play](https://github.com/spacemeowx2/switch-lan-play) en un contenedor con la red del host, binario
  oficial verificado por SHA-256, y un script para ver el tráfico con el relay y cambiar de servidor.
- **Herramientas de SD** ([sd-tools/](sd-tools/)): instala en la SD por USB-MTP (o lector) la build de
  [ldn_mitm](https://github.com/spacemeowx2/ldn_mitm) que corresponde a la versión de Atmosphère detectada, con copia
  de seguridad del sysmodule anterior, y otro script para quitarlo si da problemas.
- **Diagnóstico de un cuelgue de Vulkan** ([vulkan-diagnostico/](vulkan-diagnostico/)): investigación de un
  bloqueo de GPU en [mkw-recomp](https://github.com/adriadam10/mkw-recomp) con NVIDIA en Windows hasta dar con el
  disparador (graphics pipeline library), con la prueba que lo reproduce y dos parches.

## Capturas

Son servicios sin interfaz y scripts de terminal; esta es su salida real en las pruebas, con una biblioteca de
ejemplo de un solo fichero inventado:

<p align="center"><img src="docs/screenshots/01-pruebas.png" alt="Salida de las pruebas" width="90%"></p>

## Arquitectura

```mermaid
flowchart LR
    subgraph Servidor["Servidor Linux (Docker)"]
        N["nut-docker<br/>:9000 Basic Auth"]
        D["dbi-nginx<br/>:8080 índice JSON"]
        L["lan-play<br/>red del host, pcap"]
        B[("Biblioteca propia<br/>solo lectura")]
        B --> N
        B --> D
    end
    S["Nintendo Switch<br/>(Tinfoil / DBI)"] -- HTTP --> N
    S -- HTTP --> D
    S -- "LAN local<br/>(ldn_mitm)" --> L
    L -- UDP --> R["Relay público<br/>switch-lan-play"]
    T["sd-tools"] -- "USB-MTP o lector" --> SD[("SD de la Switch")]
```

- **Nut** y **DBI** son dos formas de instalar lo mismo: Nut habla el protocolo de tiendas de Tinfoil y DBI se
  conforma con un listado JSON de nginx. Las dos montan la biblioteca en solo lectura.
- **lan-play** hace que la Switch vea a los jugadores del relay como si estuvieran en su red local. La Switch se
  configura con este servidor como puerta de enlace y ldn_mitm convierte el modo «inalámbrico local» en LAN.
- **sd-tools** prepara la parte de la consola (ldn_mitm) sin sacar la SD.

## Tecnologías

- Bash, Docker y Docker Compose
- nginx (autoindex JSON, HTTP Basic)
- Python (parche sobre el servidor HTTP de nut)
- libpcap / tcpdump, jmtpfs (USB-MTP)
- PowerShell, Vulkan y el registro de eventos de Windows (diagnóstico)

## Puesta en marcha

Requisitos: Linux con Docker y el plugin Compose, `git`, `openssl`, `curl` y `unzip`. Para `sd-tools`, además
`jmtpfs` y `lsusb` (o un lector de tarjetas). Cada carpeta es independiente.

```bash
git clone https://github.com/pau-olive/switch-homelab.git
cd switch-homelab
```

### Nut

```bash
cd nut-docker
./instalar.sh            # clona blawar/nut a un commit fijo, aplica el parche y crea .env
nano .env                # ROM_DIR, NUT_USER, NUT_PASS, PUBLIC_HOST
./start-nut.sh           # construye la imagen y arranca
```

El primer arranque descarga la titledb de nut (unos 3 GB) y el servidor no responde hasta que termina (unos
minutos). Se guarda en `nut/titledb/` y los siguientes arranques son inmediatos.

### Índice para DBI

```bash
cd dbi-nginx
cp .env.example .env && nano .env    # ROM_DIR y puerto
./crear-usuario.sh switch            # pide la contraseña y escribe .htpasswd
docker compose up -d
```

### lan-play

```bash
cd lan-play
cp .env.example .env && nano .env    # LANPLAY_NETIF: interfaz conectada a la red de la Switch
./lanplay-ctl.sh start
```

En la Switch: IP manual en la misma red, puerta de enlace = la IP de este servidor, DNS cualquiera.

### Instalar ldn_mitm en la SD

```bash
cd sd-tools
./switch-sd-push.sh --info                   # detecta la SD y la versión de Atmosphère, no copia nada
./switch-sd-push.sh                          # descarga y copia la build que toca
./switch-sd-push.sh ldn_mitm /media/$USER/SWITCH   # con la SD en un lector
```

## Uso

```text
$ ./lanplay-ctl.sh servidores        # relays públicos conocidos
$ ./lanplay-ctl.sh servidor switch.servegame.com:11451
$ ./lanplay-ctl.sh estado
contenedor: lanplay  Up 3 hours
relay configurado: switch.lan-play.com:11451
ip del relay: <ip del relay>

$ curl -i http://localhost:9000/           # Nut con login activado
HTTP/1.0 401 Unauthorized
WWW-Authenticate: Basic realm="Nut"
$ curl -u usuario:contraseña http://localhost:9000/api/files    # con credenciales: la biblioteca en JSON
{"0100000000000000": {"base": [{"titleId": "0100000000000000", "path": "/switch/...", ...}], "dlc": [], "update": []}}
```

En Tinfoil: *File browser* -> nueva fuente HTTP con el host, el puerto 9000 y el usuario de `.env`.
En DBI: *Home menu* -> fuente HTTP con `http://<host>:8080/` y el usuario de `.htpasswd`.

## Estructura del repositorio

```
nut-docker/
  docker-compose.yml        Nut headless, biblioteca en solo lectura, credenciales por entorno
  instalar.sh               Clona blawar/nut a un commit fijo y aplica patches/
  start-nut.sh              Comprueba .env y la biblioteca, arranca y muestra la URL
  nut.conf                  Configuración de nut (escaneo de /switch, servidor)
  patches/                  Parche de autenticación (GPL-3.0, como nut)
dbi-nginx/                  nginx con índice JSON + crear-usuario.sh
lan-play/                   Dockerfile, entrypoint, lanplay-ctl.sh y lista de relays
sd-tools/                   switch-sd-push.sh y quitar-ldnmitm.sh
vulkan-diagnostico/         Informe, prueba-larga.ps1, guion de mandos y parches para mkw-recomp
docs/cover.png              Portada
```

## Decisiones técnicas

- **Parchear Nut en vez de poner un proxy delante.** El servidor de Nut ya tenía el código de login, comentado y
  atado a una base de usuarios. Tinfoil manda la cabecera `Authorization` directamente, así que bastaba con
  reactivar la comprobación leyendo `NUT_USER`/`NUT_PASS` del entorno (sin usuario definido sigue abierto como el
  original) y comparar con `hmac.compare_digest` para no filtrar la contraseña por tiempos. `instalar.sh` fija el
  commit de nut para que el parche siempre aplique.
- **Binarios de terceros descargados, no copiados.** El Dockerfile de lan-play baja la release oficial y comprueba
  su SHA-256; `switch-sd-push.sh` baja el zip de ldn_mitm de GitHub y lo normaliza (algunas releases traen una
  carpeta intermedia). Así el repositorio no redistribuye nada ajeno y siempre se sabe de dónde sale cada binario.
- **Resolver el relay en cada arranque.** Los relays públicos usan DNS dinámico y lan-play solo acepta una IP, así
  que el `entrypoint.sh` resuelve el nombre al arrancar el contenedor en lugar de fijar la IP en la configuración.
- **Elegir la build de ldn_mitm por la versión de Atmosphère.** Cada versión de Atmosphère necesita una build
  concreta y una equivocada da un error fatal al arrancar. El script lee la versión de `package3` en la propia SD,
  la cruza con la tabla del README de ldn_mitm, guarda una copia del sysmodule que hubiera y deja `quitar-ldnmitm.sh`
  como salida de emergencia desde Hekate.
- **Medir antes de parchear (diagnóstico de Vulkan).** En lugar de probar arreglos a ciegas, cada hipótesis se
  probó con la misma vuelta automatizada de 30 minutos y cruzando el log del juego con los eventos `nvlddmkm` de
  Windows; el Xid 13 simultáneo en muchos SM señalaba al código del shader y no a la lógica del juego. Detalles en
  [vulkan-diagnostico/README.md](vulkan-diagnostico/README.md).

## Estado y siguientes pasos

- Nut, DBI y lan-play llevan meses funcionando en mi servidor con esta misma configuración.
- `switch-sd-push.sh` conoce las builds de ldn_mitm hasta Atmosphère 1.11.1; para versiones nuevas hay que añadir la
  pareja a la tabla `ams_to_build`.
- ryu_ldn_nx no tiene releases estables en un sitio fijo: el script lo admite, pero hay que descomprimirlo a mano en
  `sd-tools/cache/ryu_ldn_nx/`.
- Los parches de mkw-recomp no se han enviado como pull request.

## Licencia

- Scripts, configuración y documentación propios: [MIT](LICENSE), Pau Olivé.
- [nut-docker/patches/](nut-docker/patches/): obra derivada de [blawar/nut](https://github.com/blawar/nut),
  **GPL-3.0** como el original ([LICENSE-nut](nut-docker/patches/LICENSE-nut)).
- [vulkan-diagnostico/patches/](vulkan-diagnostico/patches/): obra derivada de
  [adriadam10/mkw-recomp](https://github.com/adriadam10/mkw-recomp), **MIT**, Copyright (c) 2026 Adrià
  ([LICENSE-mkw-recomp](vulkan-diagnostico/patches/LICENSE-mkw-recomp)).
- nut, switch-lan-play, ldn_mitm y ryu_ldn_nx son de sus autores y no se incluyen aquí.

## Autor

Pau Olivé - https://pau-olive.github.io - https://github.com/pau-olive
