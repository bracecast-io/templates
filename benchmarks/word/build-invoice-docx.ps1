#requires -Version 7.0
<#
.SYNOPSIS
  Writes invoice-email.docx: the Word template the out-of-the-box flow of the invoice email benchmark fills with the
  Word Online (Business) connector's "Populate a Microsoft Word template" (methods/invoice-email.md).

.DESCRIPTION
  Plain text content controls, named as the flow fills them, for the invoice and its customer, and a repeating
  section for the lines. Built from text so the template is reviewable and needs no Word to make.
#>
$ErrorActionPreference = 'Stop'
Add-Type -AssemblyName System.IO.Compression, System.IO.Compression.FileSystem

$id = 100
function Field([string] $name, [string] $style = '') {
  $script:id++
  "<w:sdt><w:sdtPr><w:alias w:val=""$name""/><w:tag w:val=""$name""/><w:id w:val=""$script:id""/><w:text/></w:sdtPr><w:sdtContent><w:r>$style<w:t>$name</w:t></w:r></w:sdtContent></w:sdt>"
}
function Para([string] $content, [string] $props = '') { "<w:p>$props$content</w:p>" }
function Run([string] $text, [string] $style = '') { "<w:r>$style<w:t xml:space=""preserve"">$text</w:t></w:r>" }
function Cell([string] $content, [int] $width, [string] $align = 'left') {
  "<w:tc><w:tcPr><w:tcW w:w=""$width"" w:type=""dxa""/></w:tcPr><w:p><w:pPr><w:jc w:val=""$align""/></w:pPr>$content</w:p></w:tc>"
}
$bold = '<w:rPr><w:b/></w:rPr>'
$big = '<w:rPr><w:b/><w:sz w:val="40"/></w:rPr>'
$widths = 4680, 1400, 1640, 1640

$header = '<w:tr>' + (Cell (Run 'Item' $bold) $widths[0]) + (Cell (Run 'Quantity' $bold) $widths[1] 'right') + (Cell (Run 'Price' $bold) $widths[2] 'right') + (Cell (Run 'Amount' $bold) $widths[3] 'right') + '</w:tr>'
$lineRow = '<w:tr>' + (Cell (Field 'Item') $widths[0]) + (Cell (Field 'Quantity') $widths[1] 'right') + (Cell (Field 'Price') $widths[2] 'right') + (Cell (Field 'Amount') $widths[3] 'right') + '</w:tr>'
$id++
$repeat = "<w:sdt><w:sdtPr><w:alias w:val=""Lines""/><w:tag w:val=""Lines""/><w:id w:val=""$id""/><w15:repeatingSection/></w:sdtPr><w:sdtContent>" +
  "<w:sdt><w:sdtPr><w:id w:val=""$($id + 1)""/><w15:repeatingSectionItem/></w:sdtPr><w:sdtContent>$lineRow</w:sdtContent></w:sdt>" +
  '</w:sdtContent></w:sdt>'
$id += 2
$grid = '<w:tblGrid>' + (($widths | ForEach-Object { "<w:gridCol w:w=""$_""/>" }) -join '') + '</w:tblGrid>'
$table = "<w:tbl><w:tblPr><w:tblW w:w=""0"" w:type=""auto""/><w:tblBorders><w:insideH w:val=""single"" w:sz=""4"" w:color=""BFBFBF""/></w:tblBorders></w:tblPr>$grid$header$repeat</w:tbl>"

$body = @(
  Para (Run 'Invoice' $big)
  Para ((Run 'Invoice number: ') + (Field 'InvoiceNumber'))
  Para ((Run 'Date: ') + (Field 'Date'))
  Para ''
  Para (Run 'Bill to' $bold)
  Para (Field 'CustomerName')
  Para (Field 'CustomerStreet')
  Para (Field 'CustomerCity')
  Para ''
  $table
  Para ''
  Para ((Run 'Total: ' $bold) + (Field 'Total' $bold)) '<w:pPr><w:jc w:val="right"/></w:pPr>'
) -join ''

$document = @"
<?xml version="1.0" encoding="UTF-8" standalone="yes"?>
<w:document xmlns:w="http://schemas.openxmlformats.org/wordprocessingml/2006/main" xmlns:w15="http://schemas.microsoft.com/office/word/2012/wordml" xmlns:mc="http://schemas.openxmlformats.org/markup-compatibility/2006" mc:Ignorable="w15"><w:body>$body<w:sectPr><w:pgSz w:w="12240" w:h="15840"/><w:pgMar w:top="1440" w:right="1440" w:bottom="1440" w:left="1440" w:header="720" w:footer="720" w:gutter="0"/></w:sectPr></w:body></w:document>
"@
$files = [ordered]@{
  '[Content_Types].xml' = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/word/document.xml" ContentType="application/vnd.openxmlformats-officedocument.wordprocessingml.document.main+xml"/></Types>'
  '_rels/.rels' = '<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="word/document.xml"/></Relationships>'
  'word/document.xml' = $document
}
$out = Join-Path $PSScriptRoot 'invoice-email.docx'
if (Test-Path $out) { Remove-Item $out }
$zip = [IO.Compression.ZipFile]::Open($out, 'Create')
try {
  foreach ($name in $files.Keys) {
    $entry = $zip.CreateEntry($name)
    $w = [IO.StreamWriter]::new($entry.Open(), [Text.UTF8Encoding]::new($false))
    $w.Write($files[$name]); $w.Dispose()
  }
} finally { $zip.Dispose() }
Write-Host "Written $out"
