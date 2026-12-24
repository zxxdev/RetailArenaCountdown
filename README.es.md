[English](README.md) · **Español**

# RetailArenaCountdown

La cuenta atrás de arena del juego moderno (Retail): números grandes en el centro de la pantalla, un tic en los diez últimos segundos y el emblema de tu facción cuando se abren las puertas. No hace falta Gladdy.

**Para World of Warcraft 3.3.5a (Wrath of the Lich King, compilación 12340).** No está hecho para Retail ni para los clientes Classic.

[![Latest release](https://img.shields.io/github/v/release/zxxdev/RetailArenaCountdown)](https://github.com/zxxdev/RetailArenaCountdown/releases/latest)
[![License: GPL-2.0](https://img.shields.io/badge/license-GPL--2.0-blue.svg)](LICENSE)

<p align="center">
  <img src="docs/images/arena-countdown-16.png" width="540" alt="En una arena antes del combate, un 16 grande y dorado en el centro de la pantalla, sobre las barras de vida de los jugadores, con la jaula de piedra de la arena detrás.">
  <br><sub>En una arena, 16 segundos antes de que se abran las puertas. Los nombres de los jugadores están pixelados.</sub>
</p>

Antes de un combate de arena, el cliente 3.3.5a solo escribe una línea en el chat a los 60, 30 y 15 segundos. Gladdy tiene una cuenta atrás, pero necesita Gladdy entero, y en algunas de sus copias la cifra de las decenas desaparece del 59 al 11. RetailArenaCountdown es esa cuenta atrás como un addon pequeño e independiente, con los sonidos y el emblema del juego moderno.

## Qué hace

<p align="center">
  <img src="docs/images/countdown-images.png" width="720" alt="Las imágenes propias del addon sobre un fondo oscuro: el número 45 con dos cifras doradas, un 3 más grande y el emblema de la Alianza, con los rótulos de 60 a 10 segundos, de 9 a 1 y puertas abiertas.">
  <br><sub>Las imágenes del addon, tal como las enseña: dos cifras de 60 a 10, una cifra más grande de 9 a 1 y el emblema de tu facción cuando se abren las puertas.</sub>
</p>

- **Números:** desde 60 hacia abajo, en el centro de la pantalla, desde el momento en que el juego anuncia la cuenta atrás. Dos cifras hasta el 10 y después una cifra más grande de 9 a 1.
- **Barra de tiempo:** una barra roja sobre los números, como la del juego moderno, se vacía suavemente hasta que se abren las puertas y muestra el tiempo que queda como `0:42`. Se puede desactivar.
- **Sonidos:** uno a los 10 segundos, uno en cada segundo de 9 a 1 y uno final cuando se abren las puertas. Se pueden desactivar.
- **Emblema de facción:** Alianza u Horda, cuando empieza el combate.
- **Todos los idiomas del cliente:** inglés, español, portugués, alemán, francés, ruso, coreano y chino.
- **Gladdy se queda callado:** si está instalado, su propia cuenta atrás no llega a arrancar, así que las dos nunca se solapan. Sus ajustes guardados no se tocan.
- **Mensajes de jefe ocultos:** el texto grande que repite los mensajes de la arena se oculta hasta que se abren las puertas, para que no tape los números. Si otro addon ya lo había ocultado, se deja como está.
- **Se detiene antes:** ver a un enemigo mientras queda tiempo termina la cuenta atrás, porque el combate ya ha empezado.

## Instalación

1. Descarga **RetailArenaCountdown-&lt;version&gt;.zip** de la [última versión publicada](https://github.com/zxxdev/RetailArenaCountdown/releases/latest) (no los ficheros "Source code").
2. Descomprímelo en la carpeta `Interface\AddOns` de tu carpeta de WoW. Te tiene que quedar `Interface\AddOns\RetailArenaCountdown`.
3. Reinicia el juego. Al actualizar, basta con `/reload`.

## Uso

No hay nada que configurar: la cuenta atrás empieza sola en la arena. Para verla en cualquier sitio, escribe `/racd test`.

| Comando | Qué hace |
|---|---|
| `/racd` | Muestra los ajustes actuales y la lista de comandos |
| `/racd test` | Una cuenta atrás de 15 segundos, para verla fuera de la arena |
| `/racd size 64-512` | El tamaño de los números en píxeles (256 por defecto) |
| `/racd move` | Modo de movimiento: los números y la barra sobre una cuadrícula, cada uno en un recuadro que puedes arrastrar (ver más abajo). Escríbelo otra vez, o pulsa Done, para fijarlos |
| `/racd move reset` | Vuelve a la posición por defecto, un poco por encima del centro de la pantalla, con la barra sobre los números |
| `/racd grid 8-128` | El tamaño de la cuadrícula en píxeles (32 por defecto) |
| `/racd grid on`, `/racd grid off` | Dibuja la cuadrícula al mover y ajusta a ella (por defecto), o no |
| `/racd snap on`, `/racd snap off` | Ajusta al arrastrar (por defecto), o no |
| `/racd sound on`, `/racd sound off` | Reproduce los sonidos (por defecto), o nunca |
| `/racd bar on`, `/racd bar off` | Muestra la barra roja de tiempo sobre los números (por defecto), o nunca |
| `/racd bar reset` | Devuelve la barra encima de los números, donde estén ahora |
| `/racd on`, `/racd off` | Activa o desactiva el addon |
| `/racd emotes hide` | Oculta los mensajes de jefe durante la cuenta atrás (por defecto) |
| `/racd emotes show` | No toca nunca los mensajes de jefe |
| `/racd profile` | Qué perfil usa este personaje y la lista de perfiles |
| `/racd profile char` | Un perfil solo para este personaje, que empieza como copia del que tenía |
| `/racd profile <name>` | Usa un perfil, o lo crea como copia del actual |
| `/racd profile delete <name>` | Borra un perfil que este personaje no esté usando |

`/retailarenacountdown` funciona igual que `/racd`.

### Mover los números y la barra

`/racd move` enseña un 60 y una barra llena donde van a aparecer, sobre una cuadrícula que parte del centro de la pantalla, con una cruz roja en el medio y la pantalla algo oscurecida. Los números y la barra se mueven cada uno por su cuenta:

- **Arrastra** un recuadro azul con el botón izquierdo. Mientras lo mueves se ajusta a la cuadrícula, al centro y a los bordes de la pantalla y a la otra pieza, y una línea amarilla marca dónde se ha enganchado. Mantén Alt para que no se ajuste.
- **Haz clic derecho** en un recuadro para seleccionarlo. Entonces las flechas lo mueven de píxel en píxel (con Mayús, de 10 en 10), o escribe su X y su Y en la ventana: su centro, en píxeles desde el centro de la pantalla. Default lo devuelve a su sitio; Esc lo suelta.
- **La ventana** de arriba activa o desactiva la cuadrícula y el ajuste, cambia el tamaño de la cuadrícula con un deslizador de 8 a 128 píxeles, y tiene Done para fijarlo todo y Reset all, que pide un segundo clic. Arrástrala por un hueco vacío si te estorba.

La barra empieza encima de los números. En cuanto mueves cualquiera de los dos, la barra conserva su propio sitio; `/racd bar reset` la devuelve encima de los números.

### Perfiles

Todos los ajustes anteriores pertenecen a un perfil. Todos los personajes comparten el perfil `Default` hasta que uno elige otro, así que un cambio hecho en un personaje se ve en los demás. Un personaje con la interfaz colocada de otra forma puede tener el suyo con `/racd profile char`, y varios personajes pueden compartir un perfil con nombre, por ejemplo `/racd profile Healer` en cada uno. Al borrar un perfil, los personajes que lo usaban vuelven a `Default`. Los ajustes de la 1.0.0 pasan a ser el perfil `Default`.

## Conviene saber

- Sigue los mensajes de arena del cliente 3.3.5a estándar. En un servidor que los escriba de otra forma no habrá cuenta atrás.
- Solo arenas, no campos de batalla.

## ¿Problemas?

¿Has encontrado un fallo? Cuéntanoslo en las [incidencias](https://github.com/zxxdev/RetailArenaCountdown/issues).

## Créditos

- Basado en el módulo de cuenta atrás de arena de [Gladdy](https://github.com/XiconQoo/Gladdy-TBC), de XiconQoo, DnB_Junkee, Knall y Tsoukie, GPL-2.0. Las imágenes de los números y del emblema y los mensajes de arena en cada idioma vienen de Gladdy.
- Los dos sonidos son de Blizzard Entertainment, del juego moderno.

## Licencia

[GPL-2.0](LICENSE), como Gladdy, del que deriva. World of Warcraft es una marca registrada de Blizzard Entertainment; este addon no está afiliado ni respaldado por Blizzard.
