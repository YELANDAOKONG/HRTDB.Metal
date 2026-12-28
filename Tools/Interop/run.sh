#!/bin/sh
set -eu
cd "$(dirname "$0")/../.."
base="${1:-../HRTDB/HRTDB.Data.Tests/bin/Debug/net10.0}"
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
cp Tools/Interop/Program.cs "$work/"
for lib in HRTDB.Domain HRTDB.Cryptography HRTDB.Data BouncyCastle.Cryptography Newtonsoft.Json Newtonsoft.Json.Bson YamlDotNet; do
    cp "$base/$lib.dll" "$work/"
done
cat > "$work/Peer.csproj" <<'XML'
<Project Sdk="Microsoft.NET.Sdk">
  <PropertyGroup>
    <TargetFramework>net10.0</TargetFramework>
    <OutputType>Exe</OutputType>
    <ImplicitUsings>enable</ImplicitUsings>
    <RollForward>Major</RollForward>
  </PropertyGroup>
  <ItemGroup><Reference Include="*.dll"/></ItemGroup>
</Project>
XML
dotnet build "$work/Peer.csproj" --nologo
HRTDB_PEER="$work/bin/Debug/net10.0/Peer" swift test --filter liveDotNet
