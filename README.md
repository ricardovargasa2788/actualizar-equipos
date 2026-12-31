# Actualizar equipos

Dos programas para que cualquier persona mantenga su computadora al día sin saber de computación. Uno es para Windows y el otro para Mac.

La mayoría de los ataques comunes aprovechan fallas que ya tienen solución. Instalarla a tiempo evita muchos problemas.

Para revisar el antivirus y otras protecciones de Windows, use [revisar-seguridad](https://github.com/ricardovargasa2788/revisar-seguridad).

| | Windows | Mac |
| --- | --- | --- |
| Sistema operativo | Sí | Sí. Si pide reinicio, la persona lo confirma |
| Antivirus incluido | Actualiza definiciones | Actualiza XProtect |
| Drivers | Los de Windows Update, y la página oficial de su marca y componentes | Vienen con macOS |
| Office | Sí | Sí |
| Otros programas | Con winget | Solo App Store y Homebrew |
| Automático | Cada semana, opcional | Cada mes, opcional |
| Juegos | Opcional: Steam, Epic, Battle.net y Xbox | No |

## Así se ve

![Animación de la actualización de Windows, paso a paso](imagenes/actualizar.gif)

*Es la salida real del programa con datos inventados.*

## Qué gana

- Un doble clic actualiza Windows, el antivirus, los drivers, Office y los programas, en vez de buscarlos uno por uno.
- Sabe si su Windows todavía tiene soporte y qué hacer si no.
- Al final ve qué se actualizó, qué falló y si falta reiniciar.
- Puede dejarlo solo, cada semana en Windows o cada mes en Mac.
- Sirve para ayudar a familiares que no saben de computación.

**Qué esperar:** de 10 minutos a 1 hora. Puede usar la PC mientras tanto, pero guarde su trabajo: puede cerrar algún programa.

## Windows

1. Descargue la **[última versión](https://github.com/ricardovargasa2788/actualizar-equipos/archive/refs/heads/main.zip)**. Haga clic derecho en el archivo → **Extraer todo**.
2. Guarde su trabajo, cierre los programas y conecte el cargador.
3. En la carpeta `windows`, abra **SOLO REVISAR.bat** para ver qué falta sin instalar nada.
4. Abra **ACTUALIZAR MI PC.bat** y responda **Sí** al permiso.
5. Espere el resumen: verde es bien, amarillo es un aviso y rojo es un error.
6. Si pide reiniciar, reinicie y repita hasta que diga **Windows está al día**.

Windows puede mostrar un aviso porque el archivo viene de internet. Es normal, pero **revise siempre lo que descarga antes de abrirlo**.

Con **SOLO REVISAR.bat** se ve así:

![Revisión sin instalar nada](imagenes/solo-revisar.png)

### ¿Su Windows todavía tiene soporte?

El programa compara su versión con las fechas de Microsoft y le dice hasta cuándo recibe arreglos de seguridad. Si ya terminó, o faltan menos de 6 meses, le da los pasos para su caso:

![Pasos para una versión sin soporte](imagenes/sin-soporte.png)

- **Windows 11 viejo:** cómo pasar a la versión actual.
- **Windows 10:** cómo pasar a Windows 11 o inscribirse en las actualizaciones extendidas (ESU).
- **PC de una empresa:** le pide consultar a quien la administra.

No cambia la versión de Windows por su cuenta: usted decide cuándo.

### Drivers

![Marca, componentes, drivers instalados y páginas oficiales](imagenes/drivers.png)

1. **ACTUALIZAR MI PC** instala los drivers recomendados de Windows Update. Los opcionales los pregunta.
2. Luego detecta la marca y los componentes, y ofrece abrir sus páginas oficiales. Ahí, la herramienta del fabricante busca lo más nuevo para ese equipo.
3. Para ver solo los drivers, abra **REVISAR DRIVERS.bat**. No instala nada.

Reconoce Dell, HP, Lenovo, ASUS, Acer, MSI, Gigabyte, ASRock y Samsung, y componentes de NVIDIA, AMD e Intel.

- **No descarga por su cuenta de las páginas de los fabricantes.** Un driver equivocado puede dejar la PC sin video o sin red, y cada fabricante tiene su propia forma de elegirlo.
- **No toca la BIOS ni el firmware.** Solo avisa.
- Intenta crear un punto de restauración antes de instalar.
- Si un driver da problemas: **Administrador de dispositivos** → clic derecho en el dispositivo → **Propiedades** → **Controlador** → **Revertir al controlador anterior**.
- La tarea semanal instala solo los recomendados.

### Que se actualice sola cada semana

![Preguntas al activar la tarea semanal](imagenes/cada-semana.png)

1. Doble clic en **ACTIVAR CADA SEMANA.bat** y responda **Sí** al permiso.
2. Elija el día y la hora. Con **ENTER** queda el domingo a las 10 de la mañana.
3. Diga si quiere incluir juegos.
4. Si ya hay otras tareas que actualizan o cambian ajustes de Windows, las muestra y pregunta por cada una: **dejarla** (ENTER), **desactivarla** (D) o **eliminarla** (E).

Sobre esas otras tareas:

- No muestra las de Windows ni las que usan por dentro programas como Chrome o Adobe para actualizarse. Déjelas: también mantienen segura la PC.
- **Mejor desactivar que eliminar:** se puede volver a activar en el Programador de tareas.
- Antes de eliminar, guarda una copia en la carpeta **Tareas eliminadas** del Escritorio. Para devolverla: Programador de tareas → **Importar tarea**.
- Las reconoce por lo que ejecutan. Puede no ver alguna o señalar una que no estorba. Si no sabe qué es, déjela.

Qué hace:

- **Nunca reinicia sola.** Le avisa si hace falta.
- Corre con la sesión iniciada, internet y el cargador conectado. Si la PC estaba apagada, lo hace al volver a entrar.
- Guarda los últimos 12 registros en `C:\Program Files\ActualizarEquipos\registros`.

**Después puede borrar lo que descargó.** Todo queda en `C:\Program Files\ActualizarEquipos`, con accesos en **Inicio** → **Actualizar equipos** para actualizar ahora, revisar, cambiar la hora o quitarlo. Esa carpeta está protegida porque la tarea corre como administrador: en otra, como `C:\Tools`, cualquier programa podría cambiar los archivos.

Para quitarlo: **QUITAR CADA SEMANA.bat**. Si descarga una versión nueva de este programa, active la tarea otra vez.

### Juegos

Viene apagado. Si lo activa, la tarea abre las tiendas que tenga instaladas para que actualicen por su cuenta. **No garantiza que todos los juegos queden al día.** Las tiendas quedan abiertas.

| Tienda | Qué revisar una vez |
| --- | --- |
| Steam | **Parámetros** → **Descargas**. Puede dejar para después los juegos que casi no usa |
| Epic | **Biblioteca** → tres puntos del juego → **Administrar** → actualización automática |
| Battle.net | En los ajustes, que las actualizaciones automáticas estén activadas |
| Xbox y Microsoft Store | Las actualizaciones automáticas de Microsoft Store. Falta confirmar que incluya los juegos de Xbox |

Los juegos pueden descargar muchos GB. Si queda menos de 50 GB en un disco donde hay juegos de esa tienda, no la abre y le avisa. EA y Ubisoft no están incluidos.

## Mac

1. Descargue la **[última versión](https://github.com/ricardovargasa2788/actualizar-equipos/archive/refs/heads/main.zip)** y ábralo con doble clic.
2. Abra **Terminal**, escriba `bash` y un espacio.
3. Arrastre el archivo `mac/actualizar-mac.sh` a la ventana y presione **Enter**.
4. Escriba la contraseña de su Mac. No se ve mientras la escribe.

Para que se actualice solo cada mes, agregue un espacio y `--instalar` antes de presionar **Enter**. Para quitarlo, use `--desinstalar`.

En Mac, el programa también **activa** el firewall y las actualizaciones automáticas.

## Antes de usarlo en la computadora de otra persona

- Pruébelo primero en la suya.
- Confirme que tiene un respaldo.
- No lo use en equipos del trabajo: los administra la empresa.
- Para que los avisos de Mac digan su nombre, cambie `CONTACTO` al inicio del archivo.

## Problemas conocidos

- **La versión de Mac no se ha probado en un equipo real.** Solo se revisó la sintaxis.
- **SOLO REVISAR** y la detección de drivers ya se probaron en una PC real con Windows 11 26H2.
- La instalación de actualizaciones se probó con un Windows imitado (`pruebas/`). Todavía falta confirmarla en una PC real.
- La tarea semanal y los juegos, igual.
- Las fechas de soporte de Windows están en `windows/Soporte-Windows.ps1` y tienen fecha de revisión. Si Microsoft las cambia, descargue la versión nueva.
- winget puede cerrar un programa abierto para actualizarlo.
- Algunas aplicaciones, como las de Microsoft Store, se actualizan por su cuenta.

Vea qué cambió en cada versión en [CHANGELOG.md](CHANGELOG.md).

Hecho con ayuda de Claude (Anthropic). Licencia [MIT](LICENSE).
