# Decisiones automatizadas

La primera versión de backSweep se construyó sin consultar cada paso con el responsable del proyecto. Este documento recoge las decisiones que se tomaron en su lugar, para que pueda revisarlas y cambiarlas.

## Interfaz

### Burbuja propia además de `MenuBarExtra`

* **Decisión:** el menú es un `MenuBarExtra` y las vistas previas y los comandos se abren en una ventana propia con forma de burbuja.
* **Motivo:** macOS cierra la ventana de `MenuBarExtra` al perder el foco, y una limpieza que espera la contraseña tiene que seguir a la vista.
* **Impacto:** hay código propio para colocar la burbuja bajo el icono.
* **Alternativa:** usar solo `MenuBarExtra` y perder de vista el proceso con cada clic fuera.

### Cuándo se cierra la burbuja

* **Decisión:** la vista previa terminada se cierra con un clic fuera. Si está en marcha, o si es un comando real, permanece.
* **Motivo:** macOS puede pedir un permiso mientras Mole trabaja, y ese aviso cerraba la burbuja.
* **Impacto:** para apartar una vista previa en marcha hay que pulsar la X o abrir el menú.
* **Alternativa:** cerrarla siempre, como hace un menú.

### Confirmación antes de limpiar y optimizar

* **Decisión:** al elegir Limpiar u Optimizar se muestra una confirmación. El comando empieza al pulsar Limpiar ahora u Optimizar ahora.
* **Motivo:** `mo clean` borra sin preguntar y vacía la Papelera. Un clic equivocado en el menú no se podría deshacer.
* **Impacto:** un clic más.
* **Alternativa:** empezar directamente desde el menú.

### Aviso al salir con un comando en marcha

* **Decisión:** salir de la app durante una limpieza pide confirmación.
* **Motivo:** al cerrar el terminal, Mole se detendría a medias.
* **Impacto:** ninguno si no hay nada en marcha.
* **Alternativa:** impedir la salida hasta que termine.

### Opciones del gráfico

* **Decisión:** se puede elegir anillo o barras, agrupar por categoría o por carpeta y fijar un tamaño mínimo. La elección se recuerda.
* **Motivo:** el encargo pedía poder configurar mínimamente el gráfico, y la versión no tiene ventana de ajustes.
* **Impacto:** los tres controles están encima del gráfico.
* **Alternativa:** una ventana de ajustes, que queda fuera de esta versión.

### Inglés y castellano

* **Decisión:** la interfaz está en los dos idiomas y sigue el del sistema.
* **Motivo:** la documentación ya se publica en ambos.
* **Impacto:** cada texto nuevo necesita traducción. La CI lo comprueba.
* **Alternativa:** solo inglés.

### Skills y catálogos web

* **Decisión:** ReUI, shadcn/ui y las skills de diseño web se usaron como referencia de color, espacio y movimiento. No hay código suyo en la app.
* **Motivo:** sus componentes son de React y la app es de SwiftUI.
* **Impacto:** los componentes son propios y no añaden licencias.
* **Alternativa:** una interfaz web dentro de la app, más lenta y pesada.

## Mole

### Origen de las cifras

* **Decisión:** el total es el que escribe Mole y las partes salen de su lista detallada, `~/.config/mole/clean-list.txt`.
* **Motivo:** en la salida por pantalla hay líneas sin tamaño, y su suma no coincidía con el total.
* **Impacto:** si Mole cambia el formato de esa lista, la app vuelve a las líneas de la pantalla.
* **Alternativa:** usar solo la pantalla, con partes que no cuadran.

### Terminal propio

* **Decisión:** la app incluye un terminal pequeño para los comandos reales.
* **Motivo:** Mole dibuja con secuencias de terminal y `sudo` solo pide la contraseña en uno. El encargo excluye las dependencias externas.
* **Impacto:** entiende las secuencias que usa Mole, no todas las que existen.
* **Alternativa:** abrir la app Terminal, fuera de la burbuja.

## Publicación

### Firma ad hoc

* **Decisión:** la app se publica sin certificado de Apple.
* **Motivo:** certificarla exige una cuenta de pago, y contratar servicios requiere permiso.
* **Impacto:** la primera vez hay que permitir la app en Privacidad y seguridad. Tras actualizarla, macOS puede volver a pedir el Acceso total al disco.
* **Alternativa:** una cuenta del Apple Developer Program.

### Pruebas en macOS 15 y 26

* **Decisión:** la CI prueba la app en macOS 15 y en macOS 26.
* **Motivo:** son las versiones con máquinas de Apple silicon disponibles en GitHub. El trabajo de macOS 14 se canceló al empezar.
* **Impacto:** la app se compila para macOS 13, pero no se ha probado en 13 ni en 14.
* **Alternativa:** probarla a mano en esas versiones o exigir macOS 15.

### Prueba de la interfaz con un doble de Mole

* **Decisión:** la CI abre la app y pulsa sus botones. Las vistas previas usan Mole y los comandos reales, un doble que no borra nada.
* **Motivo:** en el desarrollo solo se permiten los comandos con `--dry-run`.
* **Impacto:** `mo clean` y `mo optimize` sin `--dry-run` no se han ejecutado nunca desde la app. Queda para la prueba manual.
* **Alternativa:** ninguna que respete el encargo.

### Dependabot solo para las acciones

* **Decisión:** Dependabot vigila GitHub Actions y no el paquete de Swift.
* **Motivo:** el paquete no tiene dependencias.
* **Impacto:** si algún día se añade una, hay que añadir también `swift` a `.github/dependabot.yml`.
* **Alternativa:** configurarlo ya, con ejecuciones que no encontrarían nada.

### Primer commit y contribuciones

* **Decisión:** el repositorio empezó con un commit en `main` con la licencia, y se aceptan contribuciones externas.
* **Motivo:** un pull request necesita una base, y el proyecto se publica como software abierto.
* **Impacto:** hay `CONTRIBUTING.md` y `CODE_OF_CONDUCT.md`.
* **Alternativa:** no aceptar contribuciones y quitar los dos archivos.

### Límite de tiempo de los pasos de Mole

* **Decisión:** backSweep fija las variables `MO_TIMEOUT_*` de Mole para que limite el tiempo de sus pasos con perl y no con `timeout` de coreutils.
* **Motivo:** con `timeout`, un borrado seguía unos segundos después de detener, cancelar o salir.
* **Impacto:** son variables internas de Mole. Si cambian de nombre, vuelve ese retraso, y un test con el Mole instalado lo detecta en la CI.
* **Alternativa:** buscar desde la app todos los procesos que inicia Mole y pararlos uno a uno.

### Rondas de revisión

* **Decisión:** tras tres revisiones independientes con fallos, se autorizan hasta tres más antes de fusionar.
* **Motivo:** la app lanza un comando que borra sin preguntar, y la tercera revisión aún encontró fallos en esa parte.
* **Impacto:** cada revisión gasta unos 280.000 tokens y tarda unos diez minutos. Si la sexta también encuentra fallos que impidan publicar, no se fusiona. La sexta encontró dos y el autor pidió otras tres rondas. Esa ampliación ya no es una decisión automática. La séptima encontró otros dos, la octava, dos más, y la novena, tres.
* **Alternativa:** fusionar con lo corregido y dejar que los fallos restantes aparezcan en la prueba manual.
