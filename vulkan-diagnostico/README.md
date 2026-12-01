# Diagnóstico de un cuelgue de Vulkan en mkw-recomp (NVIDIA, Windows)

[mkw-recomp](https://github.com/adriadam10/mkw-recomp) (de Adrià, licencia MIT) es una recompilación estática que
ejecuta de forma nativa en PC un juego de Switch 2. En mi equipo (Windows 11, RTX 3070 8 GB, driver 621.14) el juego
se congelaba cada 5-20 minutos de juego libre, el mismo síntoma que la incidencia
[#206](https://github.com/adriadam10/mkw-recomp/issues/206) (allí en AMD) y parecido a #13 y #22.

Esta carpeta es el trabajo de diagnóstico: cómo se acotó, la prueba que lo reproduce y dos parches. El juego y sus
ficheros no están aquí ni hacen falta para leerlo.

## Síntoma

`mkw.log` termina con esperas de *fence* que se rinden con todo ya encolado y nada compilándose, y la GPU parada en
un valor:

```
vk: fence wait 8 for 34886 gave up after 500.1 ms: reserved 34887 issued 34885 queued 34886 gpu 34885 done 34885, ...
vk: fence wait 10 for 34889 gave up after 500.5 ms: reserved 34889 issued 34889 queued 34889 gpu 34885 done 34885, ...
```

No hay `device lost`: el driver de NVIDIA reinicia el canal y Vulkan nunca da el dispositivo por perdido, así que el
informe de *breadcrumbs* del juego no llega a salir.

## Qué dijo Windows

En el registro *Sistema*, en el mismo segundo, `nvlddmkm` registra el Xid 13 en casi todos los SM a la vez y luego el
evento 153 (reinicio del canal):

```
Graphics SM Warp Exception on (GPC 5, TPC 3, SM 0): Illegal Instruction Encoding
Graphics SM Warp Exception on (GPC 4, TPC 2, SM 0): Illegal Instruction Encoding
... (8-10 SM en el mismo milisegundo)
Error occurred on GPUID: 100   (evento 153)
```

Cuando diez SM ejecutan una instrucción ilegal en el mismo instante, lo que está mal es el código máquina del shader,
no la lógica de un programa concreto. Además el *draw* que colgaba era distinto en cada ejecución.

## Pruebas (mismo recorrido con `prueba-larga.ps1`, audio desactivado)

| Build | Resultado |
|---|---|
| release v0.1.10, juego normal | cuelgue a los ~19 min |
| `main` e490348 | cuelgue a los 7,5 min |
| `main` + breadcrumbs en la espera (`gpu_crumbs_draw = 1`) | cuelgue a los 12 y a los 5 min (Xid 13) |
| `main` + el `sfence` propuesto en #281 | cuelgue a los 14 min |
| `main` + `gpl = 0` | **32 min a 60 fps (1 % bajo ~50), sin esperas rendidas ni eventos de nvlddmkm** |
| `main` + parche 0001 (GPL desactivado por defecto en NVIDIA) | **32 min limpios**, 1 % bajo 55-57 en caliente |

Conclusión: con el driver propietario de NVIDIA, las pipelines enlazadas rápido de *graphics pipeline library*
(`VK_EXT_graphics_pipeline_library`) son el disparador. No encontré un error de tiempo de vida en el lado del juego
(las librerías y las pipelines enlazadas nunca se destruyen mientras se usan), así que puede ser un fallo del driver,
pero desactivar GPL lo elimina. Con la caché de pipelines y el precalentamiento del juego, el ritmo de fotogramas sin
GPL fue igual o mejor en esta tarjeta.

## Parches

En [patches/](patches/), sobre el commit `e490348` de mkw-recomp (`git am patches/*.patch`):

1. `0001` **GPL desactivado por defecto en el driver propietario de NVIDIA.** `vk_caps_gpl` recibe el `driverID`; en
   `VK_DRIVER_ID_NVIDIA_PROPRIETARY` GPL queda apagado salvo `MKW_GPL=1`. `MKW_GPL=0` lo sigue forzando en todos.
2. `0002` **Breadcrumbs en una espera atascada.** Cuando una espera se rinde con la GPU por detrás de lo encolado y
   nada compilándose, se registran las marcas tal como están y, una vez, la lista de marcas entre la última terminada
   y la última empezada. En Windows con NVIDIA es la única forma de obtenerlas, porque el informe de pérdida del
   dispositivo nunca llega.

Los parches modifican código de mkw-recomp y se publican bajo su licencia MIT
([patches/LICENSE-mkw-recomp](patches/LICENSE-mkw-recomp)). El texto preparado para la incidencia original, en
inglés, está en [informe-upstream.en.md](informe-upstream.en.md).

## Reproducir

En Windows, con mkw-recomp instalado y sus ficheros de juego propios (no incluidos):

```powershell
# Ver qué haría, sin arrancar nada
.\prueba-larga.ps1 -Carpeta 'D:\Juegos\mkw-recomp' -Minutos 30 -Seco
# Prueba real, con GPL y sin GPL
.\prueba-larga.ps1 -Carpeta 'D:\Juegos\mkw-recomp' -Minutos 30
.\prueba-larga.ps1 -Carpeta 'D:\Juegos\mkw-recomp' -Minutos 30 -Extra 'audio = none','gpl = 0'
```

El script añade un guion de mandos ([guion-vuelta-libre.txt](guion-vuelta-libre.txt): entra a juego libre y gira el
stick a izquierda y derecha) a `mkw.ini`, vigila cada 30 s el log y los eventos de `nvlddmkm`, para al primer cuelgue
y devuelve `mkw.ini` a como estaba. El resultado queda en `prueba-larga-<fecha>.txt`.

## Estado

- Diagnóstico cerrado en mi equipo; el ajuste `gpl = 0` (o `MKW_GPL=0`) basta como solución.
- Los parches no se han enviado como pull request. La incidencia #206 se cerró por inactividad en diciembre de 2026 y
  el proyecto original sigue con GPL activado por defecto.
- El diagnóstico se hizo con ayuda de IA (Claude leyó logs y código y ejecutó las pruebas conmigo).
