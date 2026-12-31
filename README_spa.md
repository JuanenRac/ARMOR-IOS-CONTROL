<!-- =============================================================================
ARMOR-IOS-CONTROL
Copyright (C) JuanenRac (Electro Hobby 3D) <electrohobby3d@gmail.com>
GPL-3.0-or-later - see LICENSE
============================================================================= -->

<p align="center">
  <img src="images/ARMOR_BANNER.svg" alt="Banner de ARMOR-IOS-CONTROL" width="100%">
</p>

# 📱 ARMOR-IOS-CONTROL

<p align="center">
  <a href="README.md">🇺🇸 English</a> |
  🇪🇸 <b>Español</b> |
  <a href="README_fra.md">🇫🇷 Français</a> |
  <a href="README_ita.md">🇮🇹 Italiano</a> |
  <a href="README_deu.md">🇩🇪 Deutsch</a> |
  <a href="README_zho.md">🇨🇳 简体中文</a> |
  <a href="README_jpn.md">🇯🇵 日本語</a> |
  <a href="README_por.md">🇵🇹 Português</a>
</p>

### Cliente de operador para iPhone de ARMOR-SERVER: estado, armado, alarmas, centrales de alarma, cámaras y el asistente, en ocho idiomas

<p align="center">
  <img src="https://img.shields.io/badge/License-GPL%203.0--or--later-blue.svg" alt="GPL 3.0 o posterior">
  <img src="https://img.shields.io/badge/Language-Swift-f05138.svg" alt="Lenguaje">
  <img src="https://img.shields.io/badge/UI-SwiftUI-0a84ff.svg" alt="UI">
  <img src="https://img.shields.io/badge/Languages-8-00E5FF.svg" alt="Idiomas">
  <img src="https://img.shields.io/badge/Tests-731%20passing-2ea44f.svg" alt="Pruebas">
  <img src="https://img.shields.io/badge/Version-0.1.8-0f6cbd.svg" alt="Versión">
  <img src="https://img.shields.io/badge/Maturity-scaffolding-FFB020.svg" alt="Madurez">
</p>

---

**Comprobación de honestidad - qué funciona hoy:** las reglas de la app (enlace con el servidor, lectura de las respuestas, elección de dirección, bloqueo del teléfono, caja de la sesión, confianza en el certificado, política de alarmas, casos de uso, corte del MJPEG) son el paquete Swift `ArmorCore`, cubierto por 731 pruebas unitarias que se ejecutan con `swift test` en macOS o Linux, y `tools/ios_lint.py` comprueba la estructura, las ocho tablas de idiomas y el contrato sin Mac. Lo que **no** está demostrado todavía: las pantallas SwiftUI y las partes que necesitan un iPhone (Face ID, llavero, reglas de certificado, cámara en vivo, push con Firebase) no se han compilado en Xcode ni ejecutado en un dispositivo. La app también funciona de punta a punta contra un servidor simulado y un reloj simulado, con cortes y fallos incluidos (evidencia: simulador).

---

## 📋 De un vistazo

| | |
|---|---|
| Versión | `0.1.8` |
| Madurez | Andamiaje |
| Función | Cliente de operador para iPhone de ARMOR-SERVER (familia: Clients, padre: ARMOR-SERVER) |
| Tecnología | Swift 5.9+ / SwiftUI, iOS 16+ |
| Pruebas | 731 (`swift test`) |
| Idiomas | 8 (1793 frases por idioma, comprobadas por `ios_lint.py`) |
| Funciona en | Un iPhone con iOS 16+; las pruebas corren en macOS o Linux |
| En hardware real | Aún no se ha ejecutado en un iPhone ni en un Apple Watch; las reglas se prueban en Linux y la app funciona contra un servidor y un reloj simulados |
| Simulación | Un servidor simulado (`SimulatedServer`) y un reloj simulado (`SimulatedWatch`) permiten ejecutar la app de punta a punta sin hardware; los tests de escenarios usan el controlador real |
| Licencia | GPL-3.0-or-later |

**Ir a:** [Resumen](#-resumen) · [Arquitectura](#-arquitectura) · [Seguridad](#-seguridad-y-protección) · [Interfaces](#-interfaces) · [Configuración](#-configuración) · [Inicio rápido](#-inicio-rápido) · [Pruebas](#-pruebas) · [Problemas](#-resolución-de-problemas) · [Estructura](#-estructura-del-repositorio) · [Relacionados](#-proyectos-relacionados)

## 🚦 Estado del proyecto

Cada línea es una parte de este repositorio y la luz dice hasta dónde llega hoy. Está escrito con lo que el repositorio puede demostrar (pruebas, compilaciones, ejecuciones), no con lo que está planeado.

🟢 Hecho y verificado · 🟡 Funciona, con límites conocidos · 🟠 Parcial o sin verificar todavía · 🔴 No hecho o no funciona

| Área | Estado | Qué significa aquí |
|---|---|---|
| Software | 🟡 | Las reglas de la app son un paquete Swift (`ArmorCore`) y la app SwiftUI se compila para el simulador en la CI de macOS; no ha funcionado en un iPhone. |
| Pruebas | 🟡 | Pasan 731 pruebas unitarias con `swift test` en macOS o Linux, y `tools/ios_lint.py` comprueba la estructura, las tablas de los ocho idiomas y el contrato sin un Mac; ninguna prueba se ejecuta en un dispositivo. |
| Interfaz | 🟠 | Las pantallas SwiftUI se compilan para el simulador en la CI de macOS pero no se han ejecutado en un iPhone. |
| Hardware | 🟠 | No ha funcionado en un iPhone ni en un Apple Watch; la app funciona de punta a punta contra un servidor simulado y un reloj simulado, con cortes y fallos incluidos (evidencia: simulador), y la prueba en un iPhone y un reloj reales sigue pendiente. |
| Seguridad | 🟠 | El bloqueo del teléfono, la caja de la sesión y la confianza en el certificado son reglas probadas en Linux; Face ID, el llavero y las reglas del certificado no se han ejecutado en un dispositivo. |
| Integración | 🟠 | La cámara en vivo y el push mediante Firebase no se han probado; el enlace con el servidor y el análisis se prueban contra el contrato compartido. |
| Documentación | 🟡 | Ocho idiomas y el historial de cambios están al día. |

## 🎯 Resumen

* **Inicia sesión con el acceso del propio servidor:** las direcciones de la casa (en casa y fuera), usuario y contraseña; la contraseña crea una sesión HttpOnly y el teléfono nunca la guarda; con **Recordarme** solo se guarda el nombre de usuario (en el llavero de este teléfono, sin copia de seguridad). El rol **viewer** solo mira: todo botón que cambia algo queda apagado.
* **Dos direcciones:** la privada en la wifi de casa y la de fuera (un nombre DNS dinámico o la VPN) con datos móviles; si una no responde se prueba la otra y el mensaje dice qué falla.
* **Bloqueo con el teléfono:** Face ID, Touch ID o el código antes de armar, desarmar, silenciar una sirena, desbloquear y las demás órdenes críticas (activado por defecto solo con Face ID o Touch ID) y, si lo activas, para abrir la app. Tu administrador puede exigirlo, nunca bajar lo que elegiste; un teléfono sin código nunca se queda fuera y la pantalla de bloqueo siempre ofrece entrar con la contraseña. Opcionalmente (desactivado, con aviso) la sesión guardada solo se lee con el teléfono desbloqueado.
* **Armar y desarmar** tras comprobar lo que quedaría ciego o ruidoso, con el PIN para desarmar; **alarmas** que confirmar, con contador; las **centrales de alarma** (armar fuera o en casa, desarmar, silenciar la sirena) y el **historial**; **dispositivos** con Encender / Apagar y confirmación para circuitos y críticos.
* **El detalle de una alarma:** igual que la app de Android: el botón Detalles de una alarma abre una hoja con su gravedad, origen, hora y estado y todos los hechos que trae con su etiqueta en el idioma de la app (la tabla es la del contrato, leída en la biblioteca del núcleo); un hecho que la tabla no conoce se muestra tal como llega.
* **Cámaras** a través del servidor (la app nunca tiene la contraseña de la cámara): una cuadrícula donde solo corren las imágenes visibles, una vista completa con cruceta para mover la cámara y foto, y un flujo que se pide de nuevo con esperas crecientes si se corta.
* **Avisos a tu medida:** silenciar todo o mostrarlo sin sonido; apagar gravedades y tipos (una alarma crítica nunca se oculta, salvo con el interruptor que silencia todo); un archivo de sonido propio para cada gravedad y cada tipo, con botón de reproducir; y la voz que dice las alarmas (mujer, hombre, edad, estilo, velocidad, avisos de gravedad baja), con botón de prueba. Una cámara con dos objetivos en una imagen se muestra como dos ventanas. Los avisos también se muestran con la app abierta (un banner y el sonido del aviso); lo que elegiste sobre ocultar o silenciar un aviso sigue mandando.
* **El asistente:** órdenes escritas (el micrófono del teclado dicta) y, solo si lo activas en los ajustes (apagada por defecto), una orden hablada con su propio botón, con una confirmación ligada a ti para armar y desarmar, detrás del bloqueo.
* **Confianza en el certificado:** la clave del certificado de la instalación se recuerda la primera vez o se empareja con el QR de Studio; si cambia, la conexión se rechaza y se te avisa.
* **Ocho idiomas** (inglés, español, alemán, francés, italiano, japonés, chino y portugués de Portugal), a elegir en *Más > Idioma* o siguiendo al teléfono, con ayuda para cada pantalla.
* **Configurar un nodo por Bluetooth y su código de emparejamiento:** Más > Configurar un nodo busca los nodos que se anuncian, entra con un usuario del nodo o crea su administrador con el código de configuración, y ajusta su nombre, Wi-Fi, dirección, broker y modo de Bluetooth; después vuelve a buscar el nodo y dice si se unió a la red o por qué no. Muestra el código QR de un nodo (su nombre y la dirección del servidor, sin secretos) y lee uno con la cámara. Sigue a la app de Android; las reglas están probadas, la radio y la cámara no se han probado en un iPhone.
* **La salud de los nodos:** Más > Salud de los nodos (operadores y administradores) muestra lo que informa cada nodo (tiempo encendido, por qué se reinició, memoria, enlace, último error) y los avisos que levantó el servidor, con los nodos que conviene mirar primero.
* **Control de nodos (administradores):** Más > Control de nodos reinicia, pausa, reanuda, pone en espera, identifica, pide un diagnóstico o activa y termina el mantenimiento de un nodo o de todos; las órdenes delicadas piden escribir otra vez el nombre del nodo, y la línea de cada nodo muestra hasta dónde llegó. Nada borra ajustes ni credenciales ni apaga un nodo.
* **El configurador de un nodo, dentro de la app:** Más > Configurar nodos abre la página propia del nodo (por su dirección en la red de casa, o a través del servidor desde cualquier sitio), limitada a ese nodo. Guardar un archivo desde la página (la exportación de los ajustes) aún no está portado. Cuando el servidor sirve los paneles de los nodos desde un origen propio, la app le pide un billete de un solo uso y abre el panel allí, confirmando tu identidad si el servidor lo pide.
* **Los dispositivos que se conectan y el plano del radar:** *Alarmas > Conexiones* lista los dispositivos y apps que el servidor ha visto; *Más > Radar* dibuja el sitio como lo diseñó Studio, en 2D, con las personas que siguen los radares (la vista 3D de la app de Android aún no está portada).
* **Presencia y foto en el aviso (ambos apagados hasta que los actives):** un interruptor deja que el móvil diga al servidor solo la palabra *en casa* o *fuera* al cruzar el círculo del recordatorio al salir (el lugar nunca sale del móvil; el servidor necesita activar su opción «Presencia por persona»); otro añade al aviso de una cámara que dejó de responder su foto, pedida a tu propio servidor y nunca a través de un servicio de push.
* **Ocultar el texto de los avisos (apagado hasta que lo actives):** el aviso solo dice que hay uno nuevo, también con el móvil desbloqueado; el texto y la foto se ven al abrir la app. La voz de las alarmas dice entonces solo que hay un aviso nuevo. Para los push que llegan con la app cerrada lo hace una extensión de servicio de notificaciones, que necesita una firma con el grupo de apps. Sin probar en un iPhone.
* **Actualizar el equipo desde el móvil (administradores):** Más > Actualizar el equipo muestra si el servidor y el ayudante lo permiten (apagado por defecto: con el interruptor apagado no ofrece nada), lista los programas que se pueden actualizar, enseña una vista previa con la versión instalada y la publicada y un plan de un solo uso con cuenta atrás, y lo aplica tras teclear el nombre del proyecto, con tu prueba de identidad y el código de un solo uso del administrador; los pasos y el registro del trabajo se siguen en vivo y cada rechazo del servidor se dice con palabras claras.
* **Modos de armado del servidor (Fuera, En casa, Noche):** mientras el servidor tiene los modos de armado activados (Studio, Configuración > Seguridad), el botón de armar de la pantalla de estado abre un selector para armar en un modo, cambiar de uno a otro o desarmar; un modo sin nada asignado pide confirmación, un cambio a un modo que defiende menos pide el PIN como desarmar, y el estado muestra el modo en vigor. Armar desde desarmado ejecuta antes la comprobación previa al armado, como un armado normal. Con los modos apagados la app arma y desarma como antes. Sigue a la app de Android; el código y sus pruebas están escritos y no se compilaron ni se probaron en un iPhone.
* **Solar, baterías y red eléctrica, para administradores y operadores:** Más > Solar muestra las sumas (sol, consumo, estado de carga, red) y cada inversor y batería con sus números, celdas, contadores y registro de eventos; Más > Eléctrica muestra la entrada de red, los circuitos y los buses de continua con las conmutaciones; Más > Mantenimiento de baterías (solo administradores) ofrece las operaciones sencillas sobre una batería Pylontech en dos pasos (el nodo comprueba, la pantalla muestra exactamente lo que se hará y solo se escribe tras teclear de nuevo el número de serie). Las pantallas preguntan de nuevo cada pocos segundos, a un ritmo guardado en un fichero de configuración. Sigue a la app de Android; el código y sus pruebas están escritos y no se compilaron ni se probaron en un iPhone. Cada módulo de batería muestra su estado en icono, palabra y color y todas sus celdas (tensión y barra), con un parpadeo suave en los fallos que queda quieto con Reducir movimiento.
* **Tiempo, red, buscador de nodos, servicios y seguridad:** Más > Meteorología muestra el tiempo de un lugar que eliges (ahora, la lluvia de la próxima hora, 48 horas, diez días, aire, polen, sol y luna) con un radar de lluvia y nubes en directo; solo sale la coordenada del lugar y el servidor no interviene. Más > Red muestra internet, los dispositivos, los cortes y lo que ha cambiado; las pantallas Solar y Eléctrica llevan un panel que busca nodos en la red. Más > Servicios lista los programas y los nodos de campo, activos o no. Más > Seguridad gestiona el segundo factor de la cuenta, las sesiones abiertas y cómo ve el servidor al móvil (para administradores también la VPN de la casa y la dirección dinámica; la clave privada de un dispositivo se muestra una vez, no se guarda nunca y copiarla está desactivado salvo que los ajustes lo permitan). Una alarma solar, de batería o eléctrica abre su pantalla desde su detalle. Sigue a la app de Android; el código y sus pruebas están escritos y no se compilaron ni se probaron en un iPhone.
* **Todo el sistema en la pantalla de estado y una ventana para las alarmas:** la pantalla de estado cuenta los nodos de todos los tipos (radar, solar, eléctrico, central de alarma, panel de pared), no solo los nodos de radar del flujo en vivo, y al tocarla se abre su salud; mientras una alarma espera a una persona, un aviso pulsa sobre todas las pantallas menos las alarmas (rojo y rápido si es crítica, ámbar en las demás, quieto si el teléfono pide menos movimiento), dice cuál es la peor alarma y cuántas esperan, y deja abrir las alarmas, confirmar desde el aviso o cerrarlo hasta que llegue otra alarma. El teléfono también le dice al servidor el idioma de la app al registrarse para el push, de modo que el aviso llegue escrito en él. Sigue a la app de Android; el código y sus pruebas están escritos y no se probaron en un iPhone.
* **Abrir la cámara desde un aviso, y un widget en camino:** un aviso sobre una cámara (una que dejó de responder, o una alarma que levantó una cámara) lleva la acción "Abrir cámara"; al tocarla, la app pasa al lugar Cámaras con esa cámara a pantalla completa. Lo que dice un widget de la pantalla de inicio (armado, desarmado o sin datos) está listo en el núcleo en los ocho idiomas, y su código espera en `docs/widget` hasta que un Mac lo construya como destino; igual que el tile de la app de Android, solo muestra y abre la app, nunca arma ni desarma. Sigue a la app de Android; el código y sus pruebas están escritos y no se probaron en un iPhone.
* **Un teléfono de confianza, apagado hasta que lo actives:** cuando el administrador lo permite en Studio, un interruptor en Más > Bloqueo con el teléfono hace que el teléfono cree un par de claves dentro del Secure Enclave (no se puede exportar y solo funciona con el teléfono desbloqueado), registre la mitad pública en el servidor y renueve la sesión firmando un reto de un solo uso en lugar de pedir otra vez la contraseña y el código. Un teléfono que el servidor ya no conoce olvida su id, un teléfono bloqueado lo intenta más tarde, y apagar el interruptor o cerrar la sesión hace que el servidor olvide el teléfono. Sigue a la app de Android; las reglas se prueban con un servidor falso y una clave falsa, y el Secure Enclave en sí no se probó en un iPhone.
* **Las alarmas en un Apple Watch, apagadas por defecto:** un interruptor en los ajustes de la voz de las alarmas envía los avisos que verías (solo el título y el texto, nunca uno que hayas elegido ocultar) a un reloj emparejado que ejecuta la app del Apple Watch de ARMOR-WATCH, que puede confirmar una alarma con un toque; el móvil solo actúa sobre esa confirmación para una alerta que envió hace un momento, una vez y con su propia sesión. Los mensajes son los del contrato de ARMOR-WATCH, los mismos que la app Android envía a un reloj Wear OS, y se prueban en un Mac en CI; la app del Apple Watch viaja dentro de esta app (el proyecto de Xcode la incrusta y la CI compila las dos para el simulador) y nada ha corrido con un reloj real.
* **Gráficas solares que se pliegan:** la pantalla Solar dibuja el histórico que guarda ARMOR-SERVER del banco completo, de cada pack, de cada batería y sus celdas y de cada inversor, de 1 hora a 30 días, en secciones que el teléfono recuerda. Compilado y probado solo por la integración continua; no se ha ejecutado en un iPhone.
* **Modo mantenimiento de baterías (administradores y operadores; aún sin compilar: a la espera de un Mac):** Más > Modo mantenimiento de baterías pone un grupo en servicio mientras se retira un módulo un tiempo, para siempre, se sustituye, se añade o se mueve a otro grupo o nodo, para que un grupo que deja de informar no se tome por averiado. Abres una sesión (el módulo de la lista o por su pegatina, leída con la cámara), sigues las fases, lees los avisos antes del primer paso, respondes a las preguntas del nodo y registras una batería nueva solo leyendo su pegatina (nunca escrita a mano, y nunca dos veces: una serie que está en otro sitio se rechaza). Una batería que se mueve son dos sesiones enlazadas, y una que queda en camino se lista y se avisa arriba. Una batería sin serie legible recibe una clave que inventas, que empieza por `SYN-`. El Apple Watch recibe aviso de cada evento y la pantalla te lo recuerda cada hora cuando pasa el tiempo (nunca una alarma). Nunca se envía nada a una batería.

## 🧩 Papel en A.R.M.O.R.

ARMOR-IOS-CONTROL es la ventana del iPhone al mismo [ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER) que usan [ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO) y [ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL): lee y ordena a través de él y nada más, y habla el mismo contrato que la app de Android.

| Nombre | Cómo | Para qué |
|---|---|---|
| ARMOR-SERVER | HTTP `/api/v1`, MJPEG | Todo lo que la app lee y ordena; no habla con nada más |
| ARMOR-ANDROID-CONTROL | mismo contrato | `ios_lint.py` comprueba que la app solo llama a rutas que llama el cliente Android |
| ARMOR-STUDIO | QR | Empareja la clave del certificado de la instalación |

## 🏛️ Arquitectura

<p align="center">
  <img src="images/architecture.svg" alt="Arquitectura de ARMOR-IOS-CONTROL: quién lo llama, qué contiene y de qué depende" width="100%">
</p>

## 🔒 Seguridad y protección

| Amenaza | Defensa |
|---|---|
| La contraseña en el teléfono | Nunca se guarda: *Recordarme* guarda solo el nombre de usuario, en el Keychain de este teléfono, sin copias de seguridad; la sesión es una cookie HttpOnly del servidor |
| Una orden crítica con el teléfono en otras manos | Face ID, Touch ID o el código antes de armar, desarmar, silenciar una sirena, desbloquear y otras órdenes críticas; el administrador puede exigirlo, nunca bajar lo que elegiste; un teléfono sin código nunca se queda fuera |
| Un certificado cambiado o falsificado | Se recuerda la clave del certificado de la instalación la primera vez o se empareja con el QR de Studio; si cambia se rechaza la conexión y se te avisa |
| La contraseña enviada en claro | HTTP plano solo para una dirección de red privada o loopback (`NSAllowsLocalNetworking`); lo demás exige https y la app se niega a enviar la contraseña de otro modo |
| Una contraseña de cámara en el teléfono | Las cámaras pasan por el servidor: la app no tiene contraseña de cámara ni dirección RTSP |
| Un visor cambia algo | El rol *visor* solo mira: todos los botones que cambian algo están apagados; el servidor lo vuelve a comprobar |
| El asistente arma o desarma por error | Órdenes escritas (el micrófono del teclado dicta) u orden hablada solo si la activas (apagada por defecto); armar y desarmar exigen una confirmación atada a ti, tras el bloqueo del teléfono |

Los textos de permisos (Face ID, red local, Bluetooth, cámara, micrófono y ubicación, también «siempre») existen en los ocho idiomas. La ubicación solo se pide para el recordatorio al salir de casa; no sale del teléfono, salvo la palabra en casa o fuera si activas compartir tu presencia. Nada de esto ha corrido en un iPhone: Face ID, el Keychain y las reglas de certificado no se han probado en un dispositivo. Lee [docs/CLIENT_BOUNDARY.md](docs/CLIENT_BOUNDARY.md) y [SECURITY.md](SECURITY.md).

## 🔌 Interfaces

Es un cliente: llama a 81 rutas de ARMOR-SERVER (`tools/ios_lint.py` las cuenta y comprueba que el cliente Android también las llama) y corta el flujo MJPEG de las cámaras con su propio intérprete (`MjpegParser.swift`).

| Parte | Qué define |
|---|---|
| Dos direcciones | La privada en el Wi-Fi de casa y la de fuera (un nombre DNS dinámico o la VPN) con datos móviles; si una no responde se prueba la otra y el mensaje dice qué falló (`Reach.swift`, `Connector.swift`) |
| Cámaras | Una rejilla donde solo corren las imágenes visibles, una vista completa con mando para mover la cámara y una instantánea, y un flujo que se pide de nuevo con esperas crecientes si se corta |
| Push | Las alarmas llegan a una app cerrada solo por push (`Push.swift`, Firebase) y solo si el servidor tiene push activado y la instalación aporta su propio `GoogleService-Info.plist`; sin probar |

## ⚙️ Configuración

| Nombre | Valor | Qué define |
|---|---|---|
| iOS | 16.0+ | Versión mínima, definida en `project.yml` |
| Xcode / Swift | 15+ / 5.9+ | Para compilar la app / para ejecutar las pruebas |
| `MARKETING_VERSION`, `CURRENT_PROJECT_VERSION` | 0.1.8, 11 | La versión de la app, de `project.yml` |
| `GoogleService-Info.plist` | para push | El fichero propio de la instalación, nunca guardado en el repositorio |
| `pins_strict_chain` | on | Exigir además que la cadena del servidor lleve al mismo certificado guardado al emparejar (firmado eslabón a eslabón); un emparejamiento anterior a guardarlo sigue valiendo, con un aviso. Un interruptor del panel de emparejamiento de certificados lo apaga |
| `scheme_memory` | activado | A un equipo que ya respondió por https no se le envía nada por http sin cifrar; se olvida al cambiar la dirección en los ajustes u olvidar los certificados guardados |

En la app: las dos direcciones, *Recordarme*, el bloqueo del teléfono y el idioma (los ocho o seguir al teléfono) en *Más > Idioma*.

## 🚀 Inicio rápido

**Requisitos:** un Mac con Xcode 15+ e iOS 16+ para compilar la app; Swift 5.9+ (macOS o Linux) para las pruebas; Python 3.11 para las comprobaciones.

```sh
swift test                  # 731 tests of ArmorCore (macOS or Linux)
python tools/ios_lint.py    # structure, eight languages, contract (any system)
xcodegen generate           # then open ARMOR-IOS-CONTROL.xcodeproj in Xcode (on a Mac)
```

El proyecto de Xcode se genera desde `project.yml` con XcodeGen. Elige un equipo de firma, añade el icono de la app y, para el push, el `GoogleService-Info.plist` de la instalación (nunca se guarda en el repositorio). Consulta el [límite del cliente](docs/CLIENT_BOUNDARY.md).

**Un iPhone sin cuenta de Apple Developer:** el workflow manual *iOS unsigned build* (Actions > Run workflow) compila la app para el simulador y empaqueta un IPA sin firma; los dos quedan como artefactos, con su SHA-256 en el resumen de la ejecución. Descarga el IPA, comprueba su suma y fírmalo tú con tu Apple ID en AltStore o Sideloadly (My Apps > + > el IPA): la firma dura 7 días y se renueva desde la misma herramienta, y las notificaciones push no funcionan en una compilación firmada así. Nada de esto se ha ejecutado en un iPhone real.

## 🧪 Pruebas

```sh
swift test                  # macOS or Linux
python tools/ios_lint.py    # any system, no Mac needed
python -I tools/armor_ci_validate.py
```

| Fichero de pruebas | Pruebas | Qué cubre |
|---|---|---|
| `ControllerTests.swift` | 15 | Los casos de uso del controlador |
| `ClientTests.swift` | 15 | El enlace con el servidor y su interpretación |
| `LockTests.swift` | 12 | El bloqueo del teléfono |
| `ModelsTests.swift` | 12 | Los modelos leídos del servidor |
| `ReachTests.swift` | 11 | La elección entre las dos direcciones |
| `SecurityTests.swift` | 8 | El almacén de sesión y la confianza en el certificado |
| `EndpointTests.swift`, `MjpegTests.swift`, `TranslatorTests.swift` | 7 + 10 + 7 | La lectura de direcciones, el corte MJPEG y el traductor |
| `ResponseLimitTests.swift` | 2 | La respuesta más larga que la app acepta de un servidor |
| `SimulationScenarioTests.swift` | 18 | La app de punta a punta contra un servidor simulado y un reloj simulado: acceso, armado, alarmas, una alarma confirmada en el reloj, cortes y rechazos |
| `OpenCameraTests.swift`, `TrustedPhoneTests.swift`, `AlarmBannerTests.swift` | 8 + 18 + 10 | La acción de cámara de un aviso, el teléfono de confianza (sus reglas, con un servidor y una clave falsos) y la ventana de alarma |
| `ElevationFormTests.swift`, `QrImageTests.swift` | 3 + 5 | La hoja de la nueva prueba de identidad y el código QR de emparejamiento dibujado y leído como imagen (los 5 del QR necesitan un Mac) |
| `NodeBleTests.swift`, `NodeHealthTests.swift` | 17 + 5 | El canal Bluetooth de un nodo (tramas, peticiones, código de configuración, ajustes, SHA-256) y la salud de los nodos |
| `SessionAndScreensTests.swift` | 14 | Las pantallas no afirman nada sin leer: estado y permisos leídos uno a uno, alarmas tardías que siguen activas, cambio entre las dos direcciones, cola del reloj, botones de las notificaciones |
| `NodeControlTests.swift`, `ConnectionsTests.swift`, `NodePanelTests.swift`, `SiteDesignTests.swift` | 8 + 2 + 6 + 11 | El control de los nodos, las conexiones, la dirección del panel de un nodo y el plano del radar |
| `PolicyTests.swift`, `AlarmCodesTests.swift`, `AlarmFactsTests.swift` | 6 + 4 + 7 | La política de alarmas y los códigos de alarma |
| `SolarTests.swift`, `BatteryTests.swift`, `ElectricalTests.swift`, `ScreenPollingTests.swift`, `EquipmentClientTests.swift`, `AlarmRouteTests.swift`, `NetworkTests.swift`, `WeatherTests.swift`, `ServicesSecurityTests.swift` | 14 + 10 + 5 + 3 + 10 + 2 + 9 + 11 + 8 | Solar, baterías, red eléctrica y las llamadas del cliente |

Las 731 pruebas usan datos de un servidor real. `tools/ios_lint.py` pasa sin Mac: 133 ficheros Swift, 1793 frases en 8 idiomas, 86 rutas del servidor. Ninguna prueba corre en un dispositivo.

## 🏗️ Compilación y publicación

El proyecto de Xcode se genera desde `project.yml` con XcodeGen: elige un equipo de firma, añade el icono de la app a `App/Resources/Assets.xcassets/AppIcon.appiconset` y, para push, el `GoogleService-Info.plist` de la instalación. Nunca se ha compilado en Xcode.

## 🩺 Resolución de problemas

| Ves | Porque | Haz |
|---|---|---|
| Se rechaza la conexión y se te avisa | Cambió la clave del certificado de la instalación | Vuelve a emparejar con el QR de Studio si lo cambiaste a propósito |
| Ninguna de las dos direcciones responde | Dirección errónea, sin red, o http a un lugar fuera de casa (rechazado: la contraseña no se envía en claro) | Revisa las dos direcciones; usa https fuera de casa |
| `wrong_pin`, `pin_locked`, `pin_not_set` | El servidor rechaza el PIN de desarmado; la app muestra el código en tu idioma | Escribe el PIN de nuevo o espera a que acabe el bloqueo; defínelo en Studio |

## 📂 Estructura del repositorio

<p align="center">
  <img src="images/repository-structure.svg" alt="Estructura del repositorio de ARMOR-IOS-CONTROL" width="100%">
</p>

<details>
<summary>Versión en texto del árbol</summary>

```text
ARMOR-IOS-CONTROL/
├── Sources/ArmorCore/                   las reglas de la app: un paquete Swift
├── App/                                 las pantallas SwiftUI y las partes que necesitan un iPhone
├── Tests/                               731 pruebas y datos de un servidor real
├── docs/                                las guías de este repositorio
├── tools/                               las comprobaciones de CI compartidas y las herramientas del proyecto
├── .github/                             flujo de CI y plantillas de issues y pull requests
├── images/                              banner, icono y las dos imágenes de este README
├── NoticeService/                       el servicio que oculta el texto de un aviso push si se pide
├── Radar/                               la página del radar de la pantalla del tiempo
├── armor.project.json                   manifiesto: versión, rol, madurez, comando de build
├── CHANGELOG.md                         qué cambió en cada versión
├── SECURITY.md SUPPORT.md LICENSE       política de seguridad, soporte y licencia
├── CONTRIBUTING.md CODE_OF_CONDUCT.md   cómo contribuir y el código de conducta
├── Package.swift                        el paquete Swift: ArmorCore y sus pruebas
├── project.yml                          XcodeGen: de aquí se genera el proyecto de Xcode
└── .gitattributes .gitignore            ajustes de Git
```

</details>

## 🗺️ Hoja de ruta y límites conocidos

**Límites conocidos hoy**

* Nada ha corrido en un iPhone: las pantallas SwiftUI no se han compilado en Xcode; Face ID, el Keychain, las reglas de certificado, la cámara en vivo, los sonidos de los avisos, la voz y el push de Firebase están sin probar.
* Solo las reglas (`ArmorCore`) están probadas, y solo en Linux.
* La app no vigila en segundo plano: iOS no deja que una app cerrada consulte al servidor.

**Lo siguiente**

* Compilar las pantallas en Xcode y ejecutar la app en un iPhone contra el banco de pruebas CM5.
* Probar Face ID, el Keychain, las reglas de certificado, la cámara en vivo y el push.

## 🌍 Idiomas

El README y los textos existen en inglés, español, francés, italiano, alemán, chino, japonés y portugués de Portugal.

## 🔗 Proyectos relacionados

**A.R.M.O.R.** (Autonomous Radar & Multimodal Observation Range) es un sistema de seguridad perimetral hecho de repositorios independientes. Cada uno tiene su propia versión, sus propias pruebas y su propio README; esta es la familia:

* **[ARMOR-COMMON](https://github.com/JuanenRac/ARMOR-COMMON)** - Contratos de mensajes, validadores, vectores de conformidad y tipos generados
* **[ARMOR-NODE-RADAR](https://github.com/JuanenRac/ARMOR-NODE-RADAR)** - Firmware de nodo de campo para ESP32-S3 con tres radares y su propio panel web
* **[ARMOR-NODE-SOLAR](https://github.com/JuanenRac/ARMOR-NODE-SOLAR)** - Protocolos de inversores y baterías solares y los mensajes de un nodo pasarela
* **[ARMOR-NODE-ELECTRICAL](https://github.com/JuanenRac/ARMOR-NODE-ELECTRICAL)** - Nodo eléctrico: medidores, el mensaje de las lecturas de la red y las reglas de maniobra
* **[ARMOR-NODE-ALARM](https://github.com/JuanenRac/ARMOR-NODE-ALARM)** - Nodo y panel de alarma: zonas, armado, retardos, sirena y PIN, con el servidor o sin él
* **[ARMOR-NODE-HMI](https://github.com/JuanenRac/ARMOR-NODE-HMI)** - Panel táctil: el estado del sistema en una pantalla de pared, armar y reconocer, y el hogar del asistente de voz
* **[ARMOR-NODE-SOLAR-HMI](https://github.com/JuanenRac/ARMOR-NODE-SOLAR-HMI)** - Pantalla táctil solar: las baterías y los inversores tal como los conoce ARMOR-SERVER (funciona en su placa real)
* **[ARMOR-NETWORK](https://github.com/JuanenRac/ARMOR-NETWORK)** - La red local: sus dispositivos, internet y lo que cambia
* **[ARMOR-SERVER](https://github.com/JuanenRac/ARMOR-SERVER)** - Coordinador central: telemetría, alarmas, dispositivos, lecturas solares y cámaras
* **[ARMOR-STUDIO](https://github.com/JuanenRac/ARMOR-STUDIO)** - Consola web: cámaras, radar, alarmas, energía solar y el diseñador 2D/3D del emplazamiento
* **[ARMOR-ANDROID-CONTROL](https://github.com/JuanenRac/ARMOR-ANDROID-CONTROL)** - Cliente de operador Android con radar 2D/3D en vivo
* **ARMOR-IOS-CONTROL** (este repositorio) - Cliente de operador para iPhone
* **[ARMOR-WATCH](https://github.com/JuanenRac/ARMOR-WATCH)** - Cliente de reloj mínimo: avisos de alarma y confirmación de alarma
* **[ARMOR-SERVER-AI](https://github.com/JuanenRac/ARMOR-SERVER-AI)** - Política de inferencia visual que explica sus decisiones y nunca actúa
* **[ARMOR-VISION](https://github.com/JuanenRac/ARMOR-VISION)** - Zonas de cámara, máscaras y reglas de detección para la Jetson Orin NX
* **[ARMOR-VOICE-AI](https://github.com/JuanenRac/ARMOR-VOICE-AI)** - Intenciones de voz sin conexión con una confirmación que no se puede falsificar
* **[ARMOR-HARDWARE](https://github.com/JuanenRac/ARMOR-HARDWARE)** - Cajas, electrónica y la matriz de aceptación en banco
* **[ARMOR-DEVOPS](https://github.com/JuanenRac/ARMOR-DEVOPS)** - Despliegue, el banco de pruebas de la CM5, copias de seguridad y TLS
* **[ARMOR-SIMULATOR](https://github.com/JuanenRac/ARMOR-SIMULATOR)** - Simulador de telemetría sin conexión con fallos repetibles
* **[ARMOR-UPDATER](https://github.com/JuanenRac/ARMOR-UPDATER)** - Detecta, instala y actualiza los repositorios del propio ecosistema
* **[ARMOR-DOCS](https://github.com/JuanenRac/ARMOR-DOCS)** - Arquitectura, base de seguridad y la matriz de capacidades

## 📚 Documentación

* [Límites del cliente](docs/CLIENT_BOUNDARY.md): qué hace y qué nunca hace el cliente, y cómo compilarlo
* [Matriz de capacidades: qué está demostrado y qué no](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/CAPABILITY_MATRIX.md)
* [Catálogo de proyectos: versiones y cómo dependen unos repositorios de otros](https://github.com/JuanenRac/ARMOR-DOCS/blob/main/docs/PROJECT_CATALOG.md)
* [Registro de cambios de este repositorio](CHANGELOG.md)

## 🤝 Contribuir y comunidad

* Antes de un pull request ejecuta `swift test` and `python tools/ios_lint.py` and `python -I tools/armor_ci_validate.py`: debe pasar. Consulta [CONTRIBUTING.md](CONTRIBUTING.md) y el [código de conducta](CODE_OF_CONDUCT.md).
* El README existe en ocho idiomas y se genera desde las fuentes de ARMOR-DOCS: un cambio de texto se hace allí.
* Un cambio en un mensaje entre componentes empieza en ARMOR-COMMON.
* No describas como funcionando en una placa lo que solo se ha compilado.
* Informa de una vulnerabilidad en privado: [SECURITY.md](SECURITY.md). Preguntas, ideas e informes: electrohobby3d@gmail.com ([SUPPORT.md](SUPPORT.md)).

## 👤 AUTOR

**JuanenRac (Electro Hobby 3D)** · electrohobby3d@gmail.com

## 📜 LICENCIA

GPL-3.0-or-later - véase [LICENSE](LICENSE).
