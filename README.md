# Actualizar equipos

Dos programas para que cualquier persona mantenga su computadora al día sin saber de computación. Uno es para Windows y el otro para Mac.

La mayoría de los ataques comunes aprovechan fallas que ya tienen solución. Instalarla a tiempo evita muchos problemas.

| | Windows | Mac |
| --- | --- | --- |
| Sistema operativo | Sí | Sí. Si pide reinicio, la persona lo confirma |
| Antivirus incluido | Actualiza definiciones | Actualiza XProtect |
| Office | Sí | Sí |
| Otros programas | Con winget | Solo App Store y Homebrew |
| Automático cada mes | No, se abre a mano | Sí, opcional |

## Windows

1. **Code** → **Download ZIP**. Haga clic derecho en el archivo → **Extraer todo**.
2. Guarde su trabajo, cierre los programas y conecte el cargador.
3. En la carpeta `windows`, abra **SOLO REVISAR.bat** para ver qué falta sin instalar nada.
4. Abra **ACTUALIZAR MI PC.bat** y responda **Sí** al permiso.
5. Espere el resumen: verde es bien, amarillo es un aviso y rojo es un error.
6. Si pide reiniciar, reinicie y repita hasta que diga **Windows está al día**.

Windows puede mostrar un aviso porque el archivo viene de internet. Es normal, pero **revise siempre lo que descarga antes de abrirlo**.

## Mac

1. **Code** → **Download ZIP** y ábralo con doble clic.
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
- **Esta versión de Windows tampoco.** Se simplificó a partir de la original.
- winget puede cerrar un programa abierto para actualizarlo.
- Algunas aplicaciones, como las de Microsoft Store, se actualizan por su cuenta.

Hecho con ayuda de Claude (Anthropic). Licencia [MIT](LICENSE).
