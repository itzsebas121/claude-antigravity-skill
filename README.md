# claude-antigravity-skill

**Claude orquesta, los modelos de Google Antigravity programan.**

Una skill para [Claude Code](https://code.claude.com) que delega tareas de programación a cualquier modelo de Google Antigravity (Gemini 4 Neon, Carbon, Hydrogen, Orchestrator, o Claude vía Antigravity) usando la CLI oficial `agy` en modo headless, y después **verifica** el resultado ejecutando tus tests.

[English version](README.en.md)

```
Tú ──► Claude Code (orquestador)
          │  planifica, divide, elige modelo
          ▼
       agy -p  ──►  Gemini 4 Neon / Carbon / Hydrogen / Orchestrator / Claude
          │            edita archivos, corre comandos permitidos
          ▼
       Claude revisa el diff + re-ejecuta -Verify ("npm test") ──► te reporta
```

## Por qué esta y no otra

Ya existen varias skills y servidores MCP para `agy`. Esta se enfoca en lo que no cubren:

- **Windows nativo con PowerShell 7.** Sin WSL ni Git Bash.
- **Permisos acotados sin `--dangerously-skip-permissions`.** `agy` no trata `command(node)` como prefijo (solo coincide con el comando exacto), pero sí acepta `command(regex:...)`. El script genera, solo para cada llamada, una regla regex que permite una lista de comandos con cualquier argumento y **bloquea el encadenamiento** (`; & | $ \``). No modifica tu `settings.json`.
- **Verificación independiente.** Con `-Verify "npm test"` el script vuelve a ejecutar tu comando después de que el modelo termina y devuelve exit 10 si falla. El resumen del modelo es una afirmación; el test es la evidencia.
- **Todos los modelos.** Con una guía para que Claude elija el modelo según la tarea.
- **Documentación en español** (y en inglés).

## Requisitos

| Requisito | ¿Lo instala `install.ps1`? |
|---|---|
| Windows 10/11 | — |
| PowerShell 7 (`pwsh`) | Sí, con winget. Windows te pedirá permiso de administrador |
| Antigravity CLI (`agy`) | Sí, con el [instalador oficial de Google](https://antigravity.google/docs/cli/install) (verifica SHA-512, solo para tu usuario) |
| Sesión de Antigravity | Abre `agy` para que inicies sesión con Google en el navegador; el inicio de sesión lo haces tú |
| Plan de Google AI con los modelos | No: depende de tu suscripción. El setup te muestra cuántos modelos tienes |
| Git (opcional, para ver el diff) | Sí, con winget |
| Claude Code | App de escritorio o CLI. La CLI se instala con `-InstallClaudeCli` ([instalador oficial](https://code.claude.com)) |

Probado con agy 1.5.25 en Windows 11. Es posible que funcione en macOS/Linux con `pwsh`, pero no está probado.

## Instalación

Funciona en la PowerShell que trae Windows (5.1); no necesitas instalar nada antes:

```powershell
git clone https://github.com/itzsebas121/claude-antigravity-skill
cd claude-antigravity-skill
powershell -NoProfile -ExecutionPolicy Bypass -File install.ps1
```

El instalador revisa cada requisito, te pregunta antes de instalar lo que falte y copia `skills/antigravity/` a `~/.claude/skills/antigravity/`.

| Opción | Efecto |
|---|---|
| `-Yes` | Instala lo que falte sin preguntar |
| `-SkipSetup` | Solo copia la skill |
| `-Project D:\code\mi-app` | Instala la skill solo para ese proyecto |
| `-InstallClaudeCli` | Instala también la CLI de Claude Code |

Para revisar los requisitos sin instalar nada:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME\.claude\skills\antigravity\setup.ps1" -Check
```

Si usas la skill sin haber corrido el instalador, Claude ejecuta ese mismo `setup.ps1`, te dice qué falta y lo instala si le das permiso.

## Uso

Abre una sesión nueva de Claude Code y pide algo como:

> Usa Antigravity para agregar validación de email al formulario de registro. Que lo haga Neon y verifica con `npm test`.

> Delega a Gemini Carbon la migración de los componentes de clases a hooks; luego revisa el diff.

> Que Hydrogen escriba tests para `src/utils/` y Neon arregle el bug del carrito, en paralelo.

Claude escribe un prompt autocontenido, elige el modelo, ejecuta el script, revisa el diff y los tests, y si algo falla pide correcciones continuando la misma conversación (`-Conversation <id>`).

### Uso directo del script

```powershell
pwsh -NoProfile -File "$HOME/.claude/skills/antigravity/agy-delegate.ps1" `
  -WorkDir D:\code\mi-app -Model gemini-4-neon-high `
  -Prompt "Agrega slugify() en src/utils.js con tests" -Verify "npm test"
```

| Parámetro | Descripción |
|---|---|
| `-Prompt` / `-PromptFile` | La tarea (texto o archivo `.md`). |
| `-WorkDir` | Carpeta del proyecto (por defecto, la actual). |
| `-Model` | Cualquier id de `agy models`. Por defecto `gemini-4-neon-high`. |
| `-Verify` | Comando que se re-ejecuta al final en `-WorkDir` (exit 10 si falla). |
| `-Conversation` | Continúa una conversación anterior de agy. |
| `-Mode` | `accept-edits` (por defecto), `auto` o `plan` (solo planifica, no edita). |
| `-AllowCommands` | Comandos permitidos sin preguntar. Reemplaza la lista por defecto. |
| `-TimeoutMin` / `-VerifyTimeoutMin` | Límites de tiempo (20 y 10 min). |
| `-Lang` | `es` (por defecto) o `en`: idioma de las instrucciones al modelo y del informe. |
| `-SkipPermissions` | Aprueba todo (`--dangerously-skip-permissions`). No recomendado. |
| `-Sandbox` | Pasa `--sandbox` a agy. |

Códigos de salida: `0` OK · `1` agy falló / estado distinto de SUCCESS · `2` error de uso · `10` el modelo terminó pero `-Verify` falló.

Logs de cada llamada (respuesta JSON, stderr, reglas usadas, salida de la verificación): `~/.claude/antigravity/logs/`.

## Qué modelo usar

Los ids cambian: consulta `agy models`. La guía que sigue Claude:

| Tarea | Modelo |
|---|---|
| Cambios mecánicos, renombres, boilerplate, tests | `gemini-4-hydrogen-medium` / `-high` |
| Features y bugs normales | `gemini-4-neon-high` |
| Bugs difíciles, algoritmos | `gemini-4-neon-xhigh` |
| Refactors largos y multi-archivo | `gemini-4-carbon-high` |
| Tareas grandes que conviene dividir en sub-agentes | `gemini-pro-orchestrator-neon` |
| Segunda opinión de otra familia (cuota de Antigravity) | `claude-sonnet-5-5-high`, `claude-opus-5-5-high` |

## Prueba de humo

```powershell
pwsh -NoProfile -File tests/smoke.ps1 -Model gemini-4-hydrogen-medium
```

Crea un repo temporal, pide un `slugify.js` con tests, verifica con `node --test` y borra la carpeta. Usa un poco de tu cuota. Requiere Node.js.

Resultados en agy 1.5.25 / Windows 11: Hydrogen, Neon y Carbon pasan; Orchestrator (modo plan) y Claude Sonnet vía Antigravity funcionan.

## Seguridad

- El modelo edita archivos dentro de `-WorkDir` en modo `accept-edits`. Trabaja en una rama de git y revisa el diff.
- La regla regex impide encadenar comandos, pero un comando permitido puede hacer mucho por sí solo (por ejemplo `npm run <script>` o `node -e`). Ajusta `-AllowCommands` a tu proyecto.
- `-SkipPermissions` aprueba cualquier comando. Úsalo solo en entornos desechables.

## Limitaciones conocidas

- Si el modelo necesita un comando que no está permitido, se deniega solo, el modelo puede terminar sin hacer nada y la respuesta llega vacía. El aviso aparece en la sección stderr del informe.
- Los prompts se pasan como argumento: en Windows el límite es de unos 32 000 caracteres. Para algo más largo, referencia archivos del proyecto.
- El comportamiento de `agy` cambia entre versiones (formato de reglas, modo por defecto de `-p`). Si algo deja de funcionar, revisa `agy changelog`.

## Licencia

MIT. Proyecto comunitario, sin relación con Google ni Anthropic.
