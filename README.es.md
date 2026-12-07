# claude-antigravity-skill

**Claude orquesta, los modelos de Google Antigravity programan.**

Una skill para [Claude Code](https://code.claude.com) que delega trabajo a cualquier modelo de Google Antigravity (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, o Claude vía Antigravity) con la CLI oficial `agy`, y te devuelve un **informe corto y verificado**.

**Reúne lo mejor de 24 proyectos de la comunidad** en un solo script de PowerShell: cada idea reimplementada y probada en Windows (ver [créditos](ACKNOWLEDGEMENTS.md)).

[English](README.md)

![Demo: Claude delega una tarea a Gemini y recibe un informe verificado de una línea](docs/demo.gif)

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
| **Ahorra tokens de Claude** | El modelo devuelve un informe JSON forzado (`--json-schema`); Claude recibe unas 10 líneas en vez de la respuesta completa. `SKILL.md` corto y referencias que se leen solo si hacen falta. |
| **No confía en el "listo" del modelo** | Compara los archivos que dice haber cambiado con los cambios reales, avisa si tocó tests y re-ejecuta tu `-Verify` por su cuenta. |
| **Permisos acotados, sin `--dangerously-skip-permissions`** | Por llamada: regex de comandos permitidos sin encadenar (`; & \| $ \` < >`), `deny` de carpetas de credenciales (`.ssh`, `.aws`…), modo solo lectura real. No toca tu `settings.json`. |
| **Recupera respuestas perdidas** | En agy, un solo comando denegado vacía la respuesta entera. El script se lo evita al modelo y, si pasa igual, recupera el informe con un turno extra sin herramientas. |
| **Delega sola, sin que nombres modelos** | Al abrir cada sesión, Claude recibe una política de delegación y el catálogo vivo de modelos (Antigravity + subagentes Haiku/Sonnet de Claude). Tú pides la tarea; Claude decide si la hace él, la delega a Gemini o a un subagente. |
| **Elige el modelo y cuida la cuota** | `-Kind quick/code/hard/refactor/review/research/plan` elige el modelo más nuevo disponible en tu plan (un Gemini 5 se usa solo cuando aparezca). Revisa la cuota antes de gastar (0 tokens) y se detiene si estás en 0 %. |
| **Windows nativo** | PowerShell 7, sin WSL ni Git Bash. Instalador que funciona desde la PowerShell 5.1 de Windows. |
| **En español** | Documentación, informe e instrucciones al modelo en español (o inglés con `-Lang en`). |

## Instalación

### Opción A: plugin de Claude Code (recomendada)

En Claude Code escribe:

```
/plugin install antigravity --marketplace itzsebas121/claude-antigravity-skill
```

En versiones de Claude Code anteriores a la 2.1.275, en dos pasos:

```
/plugin marketplace add itzsebas121/claude-antigravity-skill
/plugin install antigravity@antigravity-skill
```

Desde la terminal: `claude plugin marketplace add itzsebas121/claude-antigravity-skill` y `claude plugin install antigravity@antigravity-skill`.

El plugin trae la skill y la delegación automática (hook `SessionStart`) sin tocar tu `settings.json`. Se activa, desactiva y actualiza desde `/plugin`. Lo que un plugin no puede hacer es instalar programas: la primera vez que haga falta, Claude ejecuta `setup.ps1 -Check` y, con tu permiso, instala PowerShell 7 y `agy` (tabla de abajo). También puedes ejecutarlo tú: `powershell -NoProfile -ExecutionPolicy Bypass -File setup.ps1` desde la carpeta de la skill.

### Opción B: script

```powershell
git clone https://github.com/itzsebas121/claude-antigravity-skill
cd claude-antigravity-skill
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
```

Usa solo una de las dos opciones: con ambas, el catálogo se inyectaría dos veces por sesión. Si pasas del script al plugin, primero `install.ps1 -RemoveAutoRoute` y borra `~/.claude/skills/antigravity`.

El instalador revisa e instala lo que falte (te pregunta antes):

| Requisito | Cómo |
|---|---|
| PowerShell 7 | winget (Windows pide permiso de administrador) |
| Antigravity CLI (`agy`) | [instalador oficial de Google](https://antigravity.google/docs/cli/install) (verifica SHA-512, solo tu usuario) |
| Sesión de Antigravity | abre `agy` para que inicies sesión con Google; eso lo haces tú |
| Plan de Google AI | no se puede instalar: el setup te muestra cuántos modelos tienes |
| Git | winget (opcional) |
| Claude Code | app de escritorio o CLI (`-InstallClaudeCli`) |

Opciones: `-Yes` (sin preguntar), `-SkipSetup` (solo copiar la skill), `-Project <ruta>` (solo para un proyecto), `-NoAutoRoute` (sin delegación automática), `-RemoveAutoRoute` (quitarla). Revisar sin instalar: `setup.ps1 -Check`.

Probado con agy 1.5.25 en Windows 11.

## Uso

En una sesión nueva de Claude Code pide la tarea normalmente, sin nombrar modelos:

> Agrega validación de email al formulario de registro, con tests.

Claude decide quién la hace y te lo dice en una línea ("Delego a Gemini 4 Neon (code)..."), escribe el brief, revisa el informe y el diff, y si algo falla manda la corrección (`-Continue`). También puedes pedirlo explícitamente: *"Pídele a Gemini una segunda opinión sobre mi diff"*.

### Delegación automática

El plugin trae un hook `SessionStart` (con el script, `install.ps1` lo agrega a `~/.claude/settings.json` y guarda copia en `settings.json.bak`). Al abrir cada sesión imprime ~500 tokens con la política y el catálogo actual:

| Tarea | Quién la hace |
|---|---|
| Edición trivial, una pregunta, un comando | Claude mismo |
| Buscar o leer código en muchos archivos | Subagente de Claude `Explore` con **Haiku** |
| Implementar, arreglar con tests, boilerplate | Antigravity `-Kind code` (Neon) · `hard` / `quick` según dificultad |
| Refactor grande · segunda opinión · investigar docs | Antigravity `refactor` / `review` (Carbon) · `research` (Hydrogen) |
| Arquitectura, requisitos ambiguos, código sensible, revisar lo delegado | Claude (Opus) |
| Antigravity sin cuota o no instalado | Subagente de Claude con **Sonnet** |

La lista de modelos sale de `agy models` (caché de 60 min) y los subagentes de Claude usan los alias `haiku`/`sonnet`/`opus`, que siempre apuntan a la versión más nueva. Ver el catálogo: `agy-delegate.ps1 -Models` (`-Refresh` para saltar la caché). Pausar: `-Set auto=off`; reactivar: `-Set auto=on`; quitarlo: desactiva el plugin en `/plugin` o, con el script, `install.ps1 -RemoveAutoRoute`. Si en una conversación dices "no delegues", Claude no delega.

### Informes: corto, una línea o completo

| `-Report` | Qué imprime |
|---|---|
| `short` (defecto) | ~10 líneas, como el ejemplo de abajo |
| `line` | Una línea si todo salió bien; si algo falla, el informe corto completo |
| `full` | El corto + la respuesta completa del modelo |

Fíjalo para siempre con `agy-delegate.ps1 -Set report=line`. Ejemplo de `line`:

```
ANTIGRAVITY OK · gemini-4-hydrogen-medium · 22s · 26402 tok · Archivos: add.js, add.test.js · verify OK · C:\Users\...\runs\20261207-154457-780
```

### Ejemplo de informe corto

```
ANTIGRAVITY · gemini-4-hydrogen-medium · code · 23s · 25034 tok · conv 65c0cf30-…
VEREDICTO: OK (exit 0)
Resumen: Created slugify.js ... and slugify.test.js with 5 test cases ...
Archivos (reales): slugify.js, slugify.test.js
Verificación del modelo: node --test: 5 tests passed, 0 failed
Verificación propia [node --test]: OK · ℹ tests 5 | ℹ pass 5 | ℹ fail 0
Detalle: ~/.claude/antigravity/runs/20261207-135035-124 (respuesta completa en response.md)
```

### Uso directo

La ruta de abajo es para la instalación con script; con el plugin, el script está en la carpeta `skills/antigravity` del plugin (Claude la encuentra solo).

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" `
  -WorkDir D:\code\mi-app -Kind code `
  -Prompt "Agrega slugify() en src/utils.js con tests" -Verify "npm test"
```

| Parámetro | Descripción |
|---|---|
| `-Prompt` / `-PromptFile` | La tarea. Los prompts de más de 20 000 caracteres van por archivo automáticamente. |
| `-WorkDir` | Carpeta del proyecto. |
| `-Kind` | `quick`, `code` (defecto), `hard`, `refactor`, `review`, `research`, `plan`. Elige el modelo. |
| `-Model` | Un id concreto de `agy models` (se valida antes de gastar). |
| `-Verify` | Tu comando de verificación; se re-ejecuta al final (exit 10 si falla). |
| `-Context "git diff"` | Ejecuta el comando y le pasa la salida al modelo como archivo. Revisiones baratas. |
| `-ReadOnly` | Prohíbe escribir archivos (automático en `review` y `research`). |
| `-Continue` | Retoma la última conversación de esa carpeta. Solo para correcciones: cuesta ~2× tokens. |
| `-AddAllow` / `-AllowCommands` | Agrega comandos permitidos / reemplaza la lista. |
| `-TimeoutMin` | 9 por defecto, para caber en el límite de 10 min de una herramienta de Claude. |
| `-Report line\|short\|full` | Nivel del informe (`-Full` = `full`). |
| `-Models` / `-Refresh` | Catálogo vivo: modelos de agy por familia, cuota, modelo que elige cada `-Kind`, subagentes de Claude. |
| `-Set clave=valor` | Preferencias guardadas: `report=line\|short\|full`, `lang=es\|en`, `auto=on\|off`. |
| `-Stats` | Tasa de éxito, segundos y tokens promedio por modelo. |
| `-Lang en` | Informe e instrucciones en inglés. |
| `-SkipPermissions` | Aprueba todo. No recomendado. |

Códigos de salida: `0` OK · `1` error · `2` uso · `3` denegado · `4` autenticación · `5` sin cuota · `6` tiempo agotado · `7` el modelo reporta partial/blocked · `10` `-Verify` falló.

## Prueba de humo

```powershell
pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
```

Probado en agy 1.5.25 / Windows 11: tarea con tests (Hydrogen, Carbon), revisión de solo lectura con `-Context` (Neon), `-Continue`, comando no permitido (el modelo reporta BLOCKED en vez de vaciar la respuesta), `-Stats`. La recuperación tras una denegación se probó directamente con `agy`; en las pruebas del script el modelo nunca llegó a necesitarla.

## Seguridad

- El modelo edita dentro de `-WorkDir`. Trabaja en una rama de git y revisa el diff.
- Un comando permitido puede hacer mucho por sí solo (`npm run <script>` ejecuta lo que diga `package.json`). Ajusta la lista con `-AllowCommands` si la tarea toca scripts o configuración de tests.
- Tus reglas guardadas en agy pueden seguir activas; revísalas con `agy -p /permissions --output-format json`.
- Las carpetas de ejecución (`~/.claude/antigravity/runs/`) guardan tus prompts; bórralas cuando no las necesites.

## Licencia

MIT. Proyecto comunitario, sin relación con Google ni Anthropic. Ideas de la comunidad: [ACKNOWLEDGEMENTS.md](ACKNOWLEDGEMENTS.md).
