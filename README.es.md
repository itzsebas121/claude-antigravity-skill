# claude-antigravity-skill

**Claude orquesta, los modelos de Google Antigravity programan.**

[Read in English](README.md)

![Demo: Claude delega una tarea a Gemini y recibe un informe verificado de una línea](docs/demo.gif)

## Instalación rápida

En Claude Code:

```
/plugin install antigravity --marketplace itzsebas121/claude-antigravity-skill
```

Consulta [Instalación](#instalación) para versiones anteriores de Claude Code, el instalador por script y los requisitos de Windows.

## Cómo usarla en Claude Code

**Solo pídelo, sin nombres de modelos (delegación automática):**

> Agrega validación de email al formulario de registro, con tests.

Claude elige al ejecutor (por ejemplo, Gemini 4 Neon con `-Kind code`), te dice en una línea a quién delegó, escribe el brief, re-ejecuta tus tests y revisa el diff.

**Nombra un modelo:**

> Usa Gemini Carbon para dividir src/cart.js en módulos.

Claude delega a Gemini Carbon (`-Model` o `-Kind refactor`) y revisa el diff cuando termina.

**Segunda opinión:**

> Pídele a Gemini que revise mi diff.

Claude ejecuta `-Kind review` con `-Context "git diff"` en modo solo lectura para que Gemini inspeccione el diff sin modificar ningún archivo.

**Investigación:**

> Haz que Hydrogen averigüe cómo pagina las facturas la API de Stripe.

Claude delega a Gemini Hydrogen con `-Kind research` en modo solo lectura y devuelve un resumen corto sin editar tu espacio de trabajo.

**Trabajo en paralelo:**

> Que Hydrogen escriba tests para src/utils/ mientras Neon arregla el bug del carrito.

Claude ejecuta ambas delegaciones en paralelo en archivos separados, luego verifica cada resultado y revisa los cambios.

**Ronda de corrección:**

Cuando `-Verify` falla (exit 10), Claude envía automáticamente el fallo de vuelta a la misma conversación con `-Continue` (hasta 2 rondas) y vuelve a ejecutar la verificación, o lo arregla directamente.

**Excluye una tarea, o pausa en todas partes:**

> Haz esta tú mismo, no delegues.

Claude se encarga de esa tarea sin llamar a Antigravity; para pausar la delegación automática entre sesiones, ejecuta `agy-delegate.ps1 -Set auto=off` (y `-Set auto=on` para reactivarla).

**Consulta modelos y cuota:**

> ¿Qué modelos y cuota de Antigravity tengo?

Claude ejecuta `agy-delegate.ps1 -Models` (0 tokens de cuota de Antigravity) y muestra tus modelos por familia, la cuota restante y qué modelo elige cada `-Kind`.

**Estadísticas:**

> ¿Cómo han ido las delegaciones esta semana?

Claude ejecuta `agy-delegate.ps1 -Stats` y muestra la tasa de éxito, los segundos promedio y los tokens promedio por modelo.

**Nivel de informe:**

> De ahora en adelante usa informes de una línea.

Claude ejecuta `agy-delegate.ps1 -Set report=line` para guardar los informes de una línea como valor por defecto para futuras delegaciones.

### Cómo se ve

Sesión ilustrativa (la línea `ANTIGRAVITY` es salida real):

```text
> Agrega un helper add(a, b) con tests de node:test

● Delegando a Antigravity · Gemini 4 Hydrogen (quick)
  ANTIGRAVITY OK · gemini-4-hydrogen-medium · 22s · 26402 tok · Files: add.js, add.test.js · verify OK

● Listo. Hydrogen creó add.js y add.test.js; re-ejecuté node --test por mi cuenta (2/2 pasaron) y revisé el diff.
```

## Cómo funciona

Una skill para [Claude Code](https://code.claude.com) que delega trabajo a cualquier modelo de Google Antigravity (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, o Claude vía Antigravity) usando la CLI oficial `agy`, y devuelve un **informe corto y verificado**.

**Reúne lo mejor de 24 proyectos de la comunidad** en un solo script de PowerShell: cada idea reimplementada y probada en Windows (ver [créditos](ACKNOWLEDGEMENTS.md)).

```
Tú ──► Claude Code (orquestador)
          │  escribe el brief, elige el tipo de tarea
          ▼
     agy-delegate.ps1 ── revisa cuota ── elige modelo ── permisos acotados
          │
          ▼
       agy -p ──► Gemini 4 Hydrogen / Neon / Carbon / Orchestrator
          │         edita, corre solo comandos permitidos, devuelve informe JSON
          ▼
     agy-delegate.ps1 ── compara con cambios reales ── re-ejecuta tus tests
          │
          ▼
     Claude recibe ~10 líneas: veredicto, resumen, archivos, avisos ──► te reporta
```

## Qué la hace distinta

| | |
|---|---|
| **Ahorra tokens de Claude** | El modelo devuelve un informe JSON forzado (`--json-schema`); Claude recibe unas 10 líneas en vez de la respuesta completa. `SKILL.md` corto, con archivos de referencia que se cargan solo cuando hacen falta. |
| **No confía en el "listo" del modelo** | Compara los archivos que dice haber cambiado con los cambios reales en disco, avisa si se tocaron tests existentes y re-ejecuta tu comando `-Verify` por su cuenta. |
| **Permisos acotados, sin `--dangerously-skip-permissions`** | Por llamada: regex de comandos permitidos sin encadenar (`; & \| $ \` < >`), reglas `deny` para carpetas de credenciales (`.ssh`, `.aws`…), modo solo lectura real. Nunca toca tu `settings.json`. |
| **Recupera respuestas perdidas** | En `agy`, un solo comando denegado vacía la respuesta entera. El script aleja al modelo de eso y, si aun así ocurre, recupera el informe con un turno extra sin herramientas. |
| **Delega sola, sin nombrar modelos** | Al iniciar cada sesión, Claude recibe una política de delegación y el catálogo vivo de modelos (Antigravity + subagentes Haiku/Sonnet de Claude). Tú pides la tarea; Claude decide si la hace él mismo, la delega a Gemini o usa un subagente. |
| **Elige el modelo y cuida la cuota** | `-Kind quick/code/hard/refactor/review/research/plan` elige el modelo más nuevo disponible en tu plan (un Gemini 5 se usa automáticamente en cuanto aparezca). Revisa la cuota antes de gastar (0 tokens) y se detiene al llegar a 0%. |
| **Windows nativo** | PowerShell 7, sin WSL ni Git Bash. El instalador funciona desde la PowerShell 5.1 integrada en Windows. |
| **Inglés y español** | Informes e instrucciones al modelo en inglés (`-Lang en`, o guárdalo con `-Set lang=en`) o español (el valor por defecto del script). |

## Instalación

### Opción A: plugin de Claude Code (recomendada)

En Claude Code, ejecuta:

```
/plugin install antigravity --marketplace itzsebas121/claude-antigravity-skill
```

En versiones de Claude Code anteriores a la 2.1.275, en dos pasos:

```
/plugin marketplace add itzsebas121/claude-antigravity-skill
/plugin install antigravity@antigravity-skill
```

Desde la terminal: `claude plugin marketplace add itzsebas121/claude-antigravity-skill` y `claude plugin install antigravity@antigravity-skill`.

El plugin incluye la skill y la delegación automática (hook `SessionStart`) sin tocar tu `settings.json`. Actívalo, desactívalo y actualízalo desde `/plugin`. Lo que un plugin no puede hacer es instalar programas: la primera vez que haga falta, Claude ejecuta `setup.ps1 -Check` y, con tu permiso, instala PowerShell 7 y `agy` (ver tabla abajo). También puedes ejecutarlo tú mismo: `powershell -NoProfile -ExecutionPolicy Bypass -File setup.ps1` desde la carpeta de la skill.

### Opción B: script

```powershell
git clone https://github.com/itzsebas121/claude-antigravity-skill
cd claude-antigravity-skill
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
```

Usa solo una de las dos opciones: con ambas, el catálogo se inyecta dos veces por sesión. Si cambias del script al plugin, primero ejecuta `install.ps1 -RemoveAutoRoute` y borra `~/.claude/skills/antigravity`.

### Requisitos

**Solo Windows por ahora.** Probado con `agy` 1.5.25 en Windows 11.

El instalador revisa e instala lo que falte (pregunta antes de instalar):

| Requisito | Cómo |
|---|---|
| PowerShell 7 | winget (Windows pide permiso de administrador) |
| Antigravity CLI (`agy`) | [instalador oficial de Google](https://antigravity.google/docs/cli/install) (verifica SHA-512, solo usuario actual) |
| Inicio de sesión en Antigravity | abre `agy` para que inicies sesión con Google; eso lo haces tú |
| Plan de Google AI | no se puede instalar: el setup muestra cuántos modelos tienes |
| Git | winget (opcional) |
| Claude Code | app de escritorio o CLI (`-InstallClaudeCli`) |

Opciones: `-Yes` (sin preguntar), `-SkipSetup` (solo copiar la skill), `-Project <path>` (solo para un proyecto), `-NoAutoRoute` (sin delegación automática), `-RemoveAutoRoute` (quitarla). Revisar sin instalar: `setup.ps1 -Check`.

## Delegación automática

El plugin incluye un hook `SessionStart` (con la instalación por script, `install.ps1` lo agrega a `~/.claude/settings.json` y guarda una copia de respaldo en `settings.json.bak`). Al iniciar cada sesión imprime ~500 tokens con la política de enrutamiento y el catálogo actual:

| Tarea | Quién se encarga |
|---|---|
| Edición trivial, una pregunta, un solo comando | Claude mismo |
| Buscar o leer código en muchos archivos | Subagente `Explore` de Claude en **Haiku** |
| Implementar, arreglar con tests, boilerplate | Antigravity `-Kind code` (Neon) · `hard` / `quick` según dificultad |
| Refactor grande · segunda opinión · investigar docs | Antigravity `refactor` / `review` (Carbon) · `research` (Hydrogen) |
| Arquitectura, requisitos ambiguos, código sensible, revisar trabajo delegado | Claude (Opus) |
| Antigravity sin cuota o no instalado | Subagente de Claude en **Sonnet** |

La lista de modelos proviene de `agy models` (caché de 60 minutos) y los subagentes de Claude usan los alias `haiku`/`sonnet`/`opus`, que siempre apuntan a la versión más nueva. Ver el catálogo: `agy-delegate.ps1 -Models` (`-Refresh` para saltar la caché). Pausar: `-Set auto=off`; reactivar: `-Set auto=on`; quitar: desactiva el plugin en `/plugin` o, con la instalación por script, ejecuta `install.ps1 -RemoveAutoRoute`. Si dices "no delegues" en una conversación, Claude no delega.

## Informes: corto, una línea o completo

| `-Report` | Qué imprime |
|---|---|
| `short` (por defecto) | ~10 líneas, como el ejemplo de abajo |
| `line` | Una línea si todo salió bien; si algo falla, el informe corto completo |
| `full` | El informe corto + la respuesta completa del modelo |

Guárdalo permanentemente con `agy-delegate.ps1 -Set report=line` (y `-Set lang=en` para informes en inglés). Ejemplo de `line`:

```
ANTIGRAVITY OK · gemini-4-hydrogen-medium · 22s · 26402 tok · Files: add.js, add.test.js · verify OK · C:\Users\...\runs\20261207-154457-780
```

### Ejemplo de informe corto

```
ANTIGRAVITY · gemini-4-hydrogen-medium · code · 23s · 25034 tok · conv 65c0cf30-…
VERDICT: OK (exit 0)
Summary: Created slugify.js ... and slugify.test.js with 5 test cases ...
Files (actual): slugify.js, slugify.test.js
Model verification: node --test: 5 tests passed, 0 failed
Own verification [node --test]: OK · ℹ tests 5 | ℹ pass 5 | ℹ fail 0
Detail: ~/.claude/antigravity/runs/20261207-135035-124 (full response in response.md)
```

## Uso directo

La ruta de abajo es para la instalación por script; con el plugin, el script está en la carpeta `skills/antigravity` del plugin (Claude lo encuentra solo).

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" `
  -WorkDir D:\code\my-app -Kind code -Lang en `
  -Prompt "Add slugify() to src/utils.js with tests" -Verify "npm test"
```

| Parámetro | Descripción |
|---|---|
| `-Prompt` / `-PromptFile` | La tarea. Los prompts de más de 20,000 caracteres se pasan por archivo automáticamente. |
| `-WorkDir` | Carpeta del proyecto. |
| `-Kind` | `quick`, `code` (por defecto), `hard`, `refactor`, `review`, `research`, `plan`. Elige el modelo. |
| `-Model` | Un ID de modelo específico de `agy models` (se valida antes de gastar tokens). |
| `-Verify` | Tu comando de verificación; se re-ejecuta al final (exit 10 si falla). |
| `-Context "git diff"` | Ejecuta el comando y le entrega su salida al modelo como archivo. Revisiones baratas. |
| `-ReadOnly` | Bloquea la escritura de archivos (automático en `review` y `research`). |
| `-Continue` | Retoma la última conversación de esa carpeta. Solo para correcciones: cuesta ~2x tokens. |
| `-AddAllow` / `-AllowCommands` | Agrega comandos permitidos / reemplaza la lista. |
| `-TimeoutMin` | 9 por defecto, para caber dentro del límite de 10 minutos de herramienta de Claude. |
| `-Report line\|short\|full` | Nivel del informe (`-Full` = `full`). |
| `-Models` / `-Refresh` | Catálogo vivo: modelos de `agy` por familia, cuota, modelo que elige cada `-Kind`, subagentes de Claude. |
| `-Set key=value` | Valores por defecto guardados: `report=line\|short\|full`, `lang=es\|en`, `auto=on\|off`. |
| `-Stats` | Tasa de éxito, segundos promedio y tokens promedio por modelo. |
| `-Lang en` | Informe e instrucciones en inglés (`es` es el valor por defecto del script). |
| `-SkipPermissions` | Aprueba todo. No recomendado. |

Códigos de salida: `0` OK · `1` error · `2` uso · `3` denegado · `4` autenticación · `5` sin cuota · `6` tiempo agotado · `7` el modelo reporta partial/blocked · `10` `-Verify` falló.

## Prueba de humo

```powershell
pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
```

Probado en agy 1.5.25 / Windows 11: tarea con tests (Hydrogen, Carbon), revisión de solo lectura con `-Context` (Neon), `-Continue`, comando no permitido (el modelo reporta BLOCKED en vez de vaciar la respuesta), `-Stats`. La recuperación tras una denegación se probó directamente con `agy`; en las pruebas del script el modelo nunca la necesitó.

## Seguridad

- El modelo edita dentro de `-WorkDir`. Trabaja en una rama de git y revisa el diff.
- Un solo comando permitido aún puede hacer mucho (`npm run <script>` ejecuta lo que diga `package.json`). Reduce la lista con `-AllowCommands` si la tarea toca scripts o configuración de tests.
- Tus reglas guardadas en `agy` pueden seguir aplicando; revísalas con `agy -p /permissions --output-format json`.
- Las carpetas de ejecución (`~/.claude/antigravity/runs/`) guardan tus prompts; bórralas cuando ya no las necesites.

## Licencia

MIT. Proyecto comunitario, no afiliado a Google ni a Anthropic. Ideas de la comunidad: [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
