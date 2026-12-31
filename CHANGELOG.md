# Cambios

## 0.5.0 (2026-12-31)

### Nuevo
- Al activar la tarea semanal, busca otras tareas programadas que actualicen o cambien ajustes de Windows. Pregunta por cada una si la deja, la desactiva o la elimina.
- Antes de eliminar una tarea guarda una copia. Si no puede guardarla, no la elimina.
- Al activarla, copia todo a `C:\Program Files\ActualizarEquipos` y crea accesos en el menú Inicio. Se puede borrar lo descargado.
- Al quitar la tarea semanal, recuerda cuáles quedaron desactivadas.

### Pruebas
- **SOLO REVISAR** y la detección de drivers funcionaron en una PC real con Windows 11 26H2.
- Falta confirmar en una PC real la instalación de actualizaciones, la tarea semanal, los juegos y la versión de Mac.

Si ya había activado la tarea semanal, abra **ACTIVAR CADA SEMANA.bat** otra vez para que use esta versión.

## 0.4.0 (2026-12-31)

### Nuevo
- Dice si su versión de Windows todavía tiene soporte y hasta cuándo. Si no, da los pasos para actualizarla.
- **SOLO REVISAR** muestra en el resumen cuántos programas tienen actualización.
- El programa muestra su número de versión al abrirlo.

### Mejor
- En una PC armada por piezas dice "Tarjeta madre", y el consejo para portátiles sale solo en portátiles.
- Ya no muestra adaptadores de red virtuales, como los de una VPN.

## 0.3.0 (2026-12-31)
- Instala los drivers recomendados de Windows Update y pregunta por los opcionales.
- Detecta la marca y los componentes, y ofrece abrir sus páginas oficiales.
- Nuevo **REVISAR DRIVERS.bat**, que no instala nada.

## 0.2.0 (2026-12-31)
- Tarea semanal opcional para Windows, que nunca reinicia sola.
- Juegos opcionales: Steam, Epic, Battle.net y Xbox.

## 0.1.0 (2026-12-31)
- Primera versión para Windows y Mac.
