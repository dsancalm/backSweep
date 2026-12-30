# Cómo funciona backSweep

[Read it in English](how-it-works.md)

backSweep no limpia nada por sí misma. Ejecuta el comando `mo`, lee lo que escribe y lo dibuja. Qué se borra lo decide siempre Mole.

## El menú y la burbuja

El menú es un `MenuBarExtra` con estilo de ventana, el control que ofrece macOS para este tipo de apps. macOS cierra esa ventana en cuanto otra recibe el foco. Eso es correcto para un menú, pero no para una limpieza que espera una contraseña.

Por este motivo las vistas previas y los comandos se abren en una segunda ventana con forma de burbuja, cuya flecha señala el icono. La burbuja de una vista previa terminada se cierra con un clic fuera. Mientras la vista previa está en marcha permanece, porque macOS puede pedir un permiso en ese momento. La de una limpieza permanece hasta que el usuario sale. Si mientras tanto se abre el menú, la burbuja se aparta, el comando sigue y la misma opción del menú vuelve a mostrarla. Si el comando termina mientras tanto, el menú indica cómo ha acabado y el resultado se conserva hasta que se ve, o hasta que se repite el mismo comando desde una vista previa más reciente.

## Seguridad

* La parte del código que trabaja en segundo plano solo acepta vistas previas y siempre añade `--dry-run`. Desde ahí no se puede iniciar una limpieza real.
* Un comando real se abre en la burbuja con una confirmación. Hasta que se pulsa **Limpiar ahora** u **Optimizar ahora** no se inicia ningún proceso. El segundo clic de un doble clic se ignora, así que no puede confirmar por accidente.
* Una vista previa nunca pide la contraseña. Mole deja entonces las cachés del sistema fuera del total, y la app lo indica.
* Mientras hay un comando en marcha, salir de backSweep pide confirmación, porque lo dejaría a medias.
* **Detener** equivale a Control-C para todo Mole. Algunos pasos de Mole se quedan con el terminal, y ahí la tecla sola pararía el paso y Mole seguiría con el siguiente.
* backSweep indica a Mole cuál de sus dos formas de limitar el tiempo de un paso debe usar. Con la otra, que necesita el `timeout` de coreutils, un borrado podría seguir unos segundos después de detener, cancelar o salir.

## La contraseña

El comando se ejecuta en un terminal dentro de la burbuja (un pseudoterminal de macOS que dibuja la app). La contraseña la pide `sudo`, no backSweep. Cada tecla llega a ese terminal al pulsarla. La app no reúne la contraseña, ni la muestra, ni la escribe en ningún sitio.

## Las cifras

El total es el que escribe Mole. Un `+` detrás indica que hay más: Mole lo añade cuando no ha podido medirlo todo, y backSweep también lo pone cuando otra herramienta borra una parte, como `npm cache · would clean`, porque Mole no la incluye en su total, o cuando Mole omite una app que está en uso. La vista previa dice entonces cuál es, porque una limpieza borra sus cachés si para entonces está cerrada.

Las partes del gráfico salen de la lista detallada que Mole deja en `~/.config/mole/clean-list.txt`, porque algunas líneas de la pantalla no llevan tamaño. Mientras la vista previa sigue en marcha esa lista todavía no existe y las partes se suman desde las líneas de la pantalla, así que pueden cambiar al final.

El espacio libre del menú es el que macOS da para usos importantes. Puede ser mayor que el de Utilidad de Discos, porque incluye lo que macOS puede borrar cuando necesita sitio.
