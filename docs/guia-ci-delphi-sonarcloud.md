# Guia del proceso Delphi, cobertura y SonarCloud

## Objetivo

El workflow [sonar-delphi.yml](../.github/workflows/sonar-delphi.yml) automatiza este orden:

1. Compilar `Project1.dproj` como `Win32 Debug`.
2. Ejecutar las pruebas DUnitX y producir el reporte NUnit XML.
3. Ejecutar DelphiCodeCoverage y generar XML con cobertura por linea.
4. Ejecutar SonarScanner y enviar el analisis a SonarQube Cloud.

Cada etapa depende de los artefactos de la anterior. El `.exe` y el `.map` deben provenir de la misma compilacion y del mismo commit que Sonar analiza.

## Requisitos previos

### Runner de GitHub Actions

El workflow necesita un runner propio (self-hosted) con Windows y estas etiquetas:

- `self-hosted`
- `Windows`
- `Delphi`

La etiqueta `Delphi` es personalizada: hay que asignarsela al runner. Si no coincide con sus etiquetas, el job quedara esperando sin comenzar.

El servicio del runner debe ejecutarse con una cuenta que pueda acceder a las herramientas y que tenga Delphi instalado y licenciado. La licencia debe estar disponible para esa cuenta de Windows, no solamente para una sesion interactiva de otro usuario.

### Herramientas y rutas

Las rutas actuales del workflow son especificas de esta maquina. Actualizalas si la VM usa otras:

| Herramienta | Ruta usada en el workflow | Para que se usa |
| --- | --- | --- |
| RAD Studio 37 | `C:\Program Files (x86)\Embarcadero\Studio\37.0` | `rsvars.bat`, MSBuild y compilador Delphi |
| MSBuild | `C:\Windows\Microsoft.NET\Framework\v4.0.30319\MSBuild.exe` | Compilar el `.dproj` |
| DelphiCodeCoverage | `C:\tools\CodeCoverage\CodeCoverage.exe` | Medir cobertura del ejecutable |
| SonarScanner | `C:\sonar-scanner\sonar-scanner-8.4.0.16527-windows-x64\bin\sonar-scanner.bat` | Enviar el analisis |

Tambien se requiere:

- DUnitX instalado y resoluble por el proyecto mediante su configuracion/ruta de busqueda.
- DelphiCodeCoverage compatible con la version de Delphi y los formatos de salida que utiliza el proyecto.
- Acceso de red desde el runner a SonarQube Cloud y permisos para analizar el proyecto.
- Un secret de GitHub llamado `SONAR_TOKEN`, creado en **Settings > Secrets and variables > Actions**. Nunca escribas el token en el YAML, el repositorio ni los logs.
- Analisis Delphi habilitado en el plan de SonarQube Cloud; la documentacion actual indica que requiere Enterprise.

## Preparar el proyecto

El proyecto esta configurado para `Win32` y `Debug`. En `Project1.dproj`, `DCC_MapFile=3` solicita el MAP detallado que necesita DelphiCodeCoverage. La compilacion del workflow valida que se creen estos archivos:

```text
Win32\Debug\Project1.exe
Win32\Debug\Project1.map
```

El ejecutable es tambien el runner de pruebas DUnitX. El simbolo `CI` evita la pausa interactiva al final del programa: el `.dpr` espera una tecla solo cuando `CI` no esta definido. El workflow define `CI` al compilar.

Para ampliar la cobertura a otras unidades, hay que agregarlas a los parametros `-u` de DelphiCodeCoverage. Actualmente se mide `Calculadora`.

## Ejecucion automatica en GitHub

El workflow se activa con `push` a `main` o `master`, y tambien se puede iniciar manualmente con **Actions > Análisis Sonar > Run workflow**.

### 1. Compilar y generar EXE/MAP

Desde la raiz del repositorio, el paso carga el entorno de RAD Studio y ejecuta:

```bat
call "%DELPHI_ROOT%\bin\rsvars.bat"
"%MSBUILD_EXE%" Project1.dproj /t:Rebuild /p:Config=Debug /p:Platform=Win32 /p:DCC_Define=CI /v:minimal
```

`rsvars.bat` configura variables y rutas de la instalacion Delphi para ese proceso. Por eso se llama y se ejecuta MSBuild en el mismo paso `cmd`; las variables de entorno de un paso no se transfieren automaticamente a otro paso de GitHub Actions.

El workflow falla si MSBuild devuelve error o si falta el `.exe` o el `.map`. No reutilices esos archivos de otro commit: el MAP debe corresponder al ejecutable y ambos al codigo que se esta analizando.

### 2. Ejecutar las pruebas DUnitX

El workflow cambia el directorio de trabajo a `Win32/Debug` y ejecuta:

```powershell
.\Project1.exe
```

DUnitX escribe el reporte NUnit XML en:

```text
Win32\Debug\dunitx-results.xml
```

El paso falla si el ejecutable retorna un codigo distinto de cero o no produce el reporte. Verifica que todas las pruebas pasen; Sonar importa resultados de tests, pero el reporte NUnit no reemplaza el reporte de cobertura.

### 3. Generar cobertura con DelphiCodeCoverage

El paso crea `Coverage` si no existe y luego ejecuta DelphiCodeCoverage sobre el MAP y el EXE recien compilados. Sus opciones principales son:

- `-m`: MAP de la compilacion actual.
- `-e`: ejecutable que DelphiCodeCoverage inicia y mide.
- `-u Calculadora`: unidades incluidas en la medicion.
- `-sp`: directorio raiz donde buscar codigo fuente.
- `-od`: directorio de salida, `Coverage`.
- `-xml`: genera el XML que consumira Sonar.
- `-xmllines`: incluye detalle de cobertura por linea. Es indispensable para evitar `No 'linehits' element found`.
- `-html`: genera reportes HTML legibles para inspeccion local.

Los archivos esperados son:

```text
Coverage\CodeCoverage_Summary.xml
Coverage\CodeCoverage_summary.html
Coverage\Calculadora(Calculadora.pas).html
Coverage\coverage-debug.log
```

El workflow comprueba que exista el XML y que incluya `<linehits>`. Si falta esa etiqueta, el paso falla antes de Sonar en vez de enviar un analisis con cobertura vacia.

DelphiCodeCoverage vuelve a ejecutar el EXE para medirlo. Esto es independiente de la ejecucion previa de DUnitX que produce el reporte NUnit.

### 4. Analizar en SonarQube Cloud

El paso usa el secret `SONAR_TOKEN` y pasa la configuracion directamente a SonarScanner. Las propiedades incluidas son:

| Propiedad | Valor actual | Funcion |
| --- | --- | --- |
| `sonar.sources` | `.` | Raiz del codigo fuente |
| `sonar.exclusions` | `Coverage/**,Win32/**,__history/**,*.dproj,*.dproj.local,*.res` | Excluye reportes, compilados e historial del analisis como fuentes |
| `sonar.organization` | `devsecops-axity` | Organizacion de SonarCloud |
| `sonar.projectKey` | `delphi-unittest` | Clave del proyecto en SonarCloud |
| `sonar.region` | `us` | Region de SonarCloud |
| `sonar.delphi.toolchain` | `DCC32` | Toolchain del proyecto Win32 |
| `sonar.delphi.compilerVersion` | `VER370` | Version del compilador |
| `sonar.delphi.conditionalDefines` | `CI` | Define condicional usado al analizar Delphi |
| `sonar.delphi.searchPath` | `.` | Directorios para resolver unidades/includes |
| `sonar.delphi.coverage.reportPaths` | `Coverage/CodeCoverage_Summary.xml` | Reporte de cobertura DelphiCodeCoverage |
| `sonar.delphi.nunit.reportPaths` | `Win32/Debug/dunitx-results.xml` | Reporte de ejecucion DUnitX/NUnit |
| `sonar.sourceEncoding` | `UTF-8` | Codificacion asumida para fuentes |

El workflow pasa estas propiedades en la linea de comandos; por tanto, no depende de `sonar-project.properties`. Si ese archivo sigue en la raiz, SonarScanner lo puede cargar automaticamente, pero las opciones `-D` del workflow prevalecen para las mismas propiedades. Para prescindir completamente del archivo, se puede quitar del repositorio una vez confirmada esta configuracion.

Automatic Analysis no importa este reporte Delphi; se necesita el analisis basado en scanner que ejecuta este workflow.

## Ejecucion manual en la VM

Los siguientes pasos sirven para diagnosticar el proceso fuera de Actions. Ejecutalos desde la raiz del repositorio salvo que se indique lo contrario.

### Compilar

En `cmd.exe`:

```bat
call "C:\Program Files (x86)\Embarcadero\Studio\37.0\bin\rsvars.bat"
"C:\Windows\Microsoft.NET\Framework\v4.0.30319\MSBuild.exe" Project1.dproj /t:Rebuild /p:Config=Debug /p:Platform=Win32 /p:DCC_Define=CI /v:minimal
```

Comprueba que existan `Win32\Debug\Project1.exe` y `Win32\Debug\Project1.map` antes de continuar.

### Ejecutar DUnitX

En PowerShell:

```powershell
Push-Location .\Win32\Debug
.\Project1.exe
if ($LASTEXITCODE -ne 0) { throw "DUnitX fallo con codigo $LASTEXITCODE" }
if (-not (Test-Path .\dunitx-results.xml)) { throw 'Falta dunitx-results.xml' }
Pop-Location
```

### Ejecutar DelphiCodeCoverage

En PowerShell, desde la raiz:

```powershell
$coverageDir = Join-Path (Get-Location) 'Coverage'
if (-not (Test-Path -LiteralPath $coverageDir -PathType Container)) {
  New-Item -ItemType Directory -Path $coverageDir | Out-Null
}
& 'C:\tools\CodeCoverage\CodeCoverage.exe' -v `
  -lt "$coverageDir\coverage-debug.log" `
  -m (Join-Path (Get-Location) 'Win32\Debug\Project1.map') `
  -e (Join-Path (Get-Location) 'Win32\Debug\Project1.exe') `
  -u Calculadora `
  -sp (Get-Location).Path `
  -od $coverageDir `
  -xml -xmllines -html
if ($LASTEXITCODE -ne 0) { throw "DelphiCodeCoverage fallo con codigo $LASTEXITCODE" }
if (-not (Select-String -Path (Join-Path $coverageDir 'CodeCoverage_Summary.xml') -Pattern '<linehits' -Quiet)) {
  throw 'El reporte no incluye linehits; verifica que se haya usado -xmllines'
}
```

### Ejecutar SonarScanner manualmente

Configura `SONAR_TOKEN` en la sesion de PowerShell sin guardarlo en el repositorio. Usa el mismo scanner y las propiedades listadas en la seccion anterior. La forma del argumento del token es:

```powershell
& 'C:\sonar-scanner\sonar-scanner-8.4.0.16527-windows-x64\bin\sonar-scanner.bat' `
  "-Dsonar.token=$env:SONAR_TOKEN" `
  "-Dsonar.organization=devsecops-axity" `
  "-Dsonar.projectKey=delphi-unittest" `
  "-Dsonar.region=us" `
  "-Dsonar.sources=." `
  "-Dsonar.exclusions=Coverage/**,Win32/**,__history/**,*.dproj,*.dproj.local,*.res" `
  "-Dsonar.delphi.toolchain=DCC32" `
  "-Dsonar.delphi.compilerVersion=VER370" `
  "-Dsonar.delphi.conditionalDefines=CI" `
  "-Dsonar.delphi.searchPath=." `
  "-Dsonar.delphi.coverage.reportPaths=Coverage/CodeCoverage_Summary.xml" `
  "-Dsonar.delphi.nunit.reportPaths=Win32/Debug/dunitx-results.xml" `
  "-Dsonar.sourceEncoding=UTF-8"
if ($LASTEXITCODE -ne 0) { throw "SonarScanner fallo con codigo $LASTEXITCODE" }
```

## Como confirmar el resultado

Antes de SonarScanner, confirma:

- El build termino sin errores y produjo el EXE y MAP.
- DUnitX termino con todos los tests aprobados y genero `dunitx-results.xml`.
- DelphiCodeCoverage termino sin error y su XML contiene `<linehits>`.
- El scanner termino con codigo `0` y publico el analisis.
- En SonarQube Cloud, el proyecto muestra las medidas de cobertura y los resultados de tests. Si el analisis termino pero la cobertura sigue en `0 %`, revisa los warnings de importacion y que los nombres de fuente del XML coincidan con las rutas analizadas.

## Problemas comunes

| Sintoma | Que revisar |
| --- | --- |
| Job esperando en GitHub | Que el runner este online y tenga las etiquetas exactas `self-hosted`, `Windows` y `Delphi`. |
| MSBuild no encuentra Delphi o falla la licencia | Que `DELPHI_ROOT` sea correcto, que `rsvars.bat` exista y que la cuenta del servicio runner tenga la licencia activada y acceso a los componentes necesarios. |
| No se genera el EXE o MAP | Revisar salida de MSBuild, plataforma `Win32`, configuracion `Debug` y `DCC_MapFile=3` en el proyecto. |
| DUnitX queda esperando o no crea XML | Confirmar que se compile con `DCC_Define=CI`, que el proceso retorne exito y que el directorio de trabajo sea `Win32\Debug`. |
| DelphiCodeCoverage no inicia | Confirmar que el EXE y MAP sean pareja de la misma build, que la ruta de fuentes sea correcta y que el `.map` contenga simbolos detallados. |
| Warning `No 'linehits' element found` | Regenerar el reporte con `-xml -xmllines`; no basta con ejecutar SonarScanner sobre un XML antiguo. |
| Coverage `0 %` sin warning de XML | Confirmar que `sonar.delphi.coverage.reportPaths` apunta al reporte nuevo y que los archivos del reporte se corresponden con los `.pas` incluidos en `sonar.sources`. |
| Scanner no autentica | Confirmar el secret `SONAR_TOKEN`, organizacion, clave de proyecto, region y conectividad de la VM. Nunca imprimir el valor del token en logs. |

El intento local de invocar `dcc32.exe` directamente indico que esa instalacion no permite ese modo de compilacion. El workflow usa MSBuild con el entorno preparado por `rsvars.bat`; valida ese paso en el runner y usa el error de MSBuild como referencia si la licencia o la edicion impiden compilar.
