# Installs your licensed Endur API jar(s) into the LOCAL Maven repo only (~/.m2).
# Find the jars your team's Eclipse/IntelliJ project already references (Endur install 'bin' / 'lib' folders).
# If the API is split across several jars, merge them or install each with its own artifactId.
param(
  [Parameter(Mandatory=$true)][string]$JarPath,       # e.g. C:\OpenLink\Endur\bin\<api jar>.jar
  [string]$Version = "LOCAL"
)
mvn install:install-file "-Dfile=$JarPath" -DgroupId=com.olf -DartifactId=endur-api "-Dversion=$Version" -Dpackaging=jar
Write-Host "Installed com.olf:endur-api:$Version. Build with: mvn -f endur/rules-core install; mvn -f endur/plugins package -Dendur.version=$Version"
