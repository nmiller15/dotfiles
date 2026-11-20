# Run a query against a SQLite database in the current directory and browse its CSV output.
# Usage: sql.ps1 'SELECT * FROM my_table'
param(
    [Parameter(Position = 0)]
    [string]$Query
)

$ErrorActionPreference = 'Stop'

if ([string]::IsNullOrWhiteSpace($Query)) {
    [Console]::Error.WriteLine('Usage: sql.ps1 "SELECT * FROM my_table"')
    exit 2
}

$Query = $Query.TrimEnd()
if (-not $Query.EndsWith(';')) {
    $Query += ';'
}

foreach ($command in @('sqlite3', 'csvlens')) {
    if (-not (Get-Command $command -ErrorAction SilentlyContinue)) {
        [Console]::Error.WriteLine("sql: $command is required")
        exit 1
    }
}

$databases = @(Get-ChildItem -LiteralPath . -File -Filter '*.db' | Sort-Object Name)
if ($databases.Count -eq 0) {
    [Console]::Error.WriteLine('sql: no .db files found in the current directory')
    exit 1
}

if ($databases.Count -eq 1) {
    $database = $databases[0].FullName
} else {
    if (-not (Get-Command fzf -ErrorAction SilentlyContinue)) {
        [Console]::Error.WriteLine('sql: fzf is required to choose between multiple .db files')
        exit 1
    }

    $selection = $databases.Name | fzf --height=10 --layout=reverse --border --prompt 'Database> '
    if ($LASTEXITCODE -ne 0 -or [string]::IsNullOrEmpty($selection)) {
        exit 0
    }
    $database = ($databases | Where-Object Name -EQ $selection | Select-Object -First 1).FullName
}

# Let sqlite3 finish before opening csvlens so SQL errors aren't hidden by the viewer.
# A file also preserves CSV fields containing embedded newlines.
$csvPath = Join-Path ([System.IO.Path]::GetTempPath()) ("sql-{0}.csv" -f [guid]::NewGuid())
try {
    & sqlite3 -batch -bail -header -csv $database $Query > $csvPath
    if ($LASTEXITCODE -ne 0) {
        exit $LASTEXITCODE
    }

    & csvlens $csvPath
    exit $LASTEXITCODE
} finally {
    Remove-Item -LiteralPath $csvPath -ErrorAction SilentlyContinue
}
