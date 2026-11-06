<?php

namespace App\Services\Documents;

use DOMDocument;
use ZipArchive;

class OoxmlPackage
{
    private const MAX_ENTRY_BYTES = 8 * 1024 * 1024;

    private function __construct(private ZipArchive $zip)
    {
    }

    public static function open(string $path): self
    {
        $zip = new ZipArchive();

        if ($zip->open($path) !== true) {
            throw new DocumentExtractionException(
                'File tidak dapat dibuka. File mungkin rusak, silakan pilih file lain.'
            );
        }

        return new self($zip);
    }

    public function has(string $name): bool
    {
        return $this->zip->locateName($name) !== false;
    }

    public function xml(string $name): ?DOMDocument
    {
        $stat = $this->zip->statName($name);
        if ($stat === false) {
            return null;
        }

        if ($stat['size'] > self::MAX_ENTRY_BYTES) {
            throw new DocumentExtractionException('Isi dokumen terlalu besar untuk diproses.');
        }

        $content = $this->zip->getFromName($name, self::MAX_ENTRY_BYTES + 1);
        if ($content === false || $content === '') {
            return null;
        }
        if (strlen($content) > self::MAX_ENTRY_BYTES) {
            throw new DocumentExtractionException('Isi dokumen terlalu besar untuk diproses.');
        }

        $dom = new DOMDocument();
        $previous = libxml_use_internal_errors(true);
        $ok = $dom->loadXML($content, LIBXML_NONET | LIBXML_NOBLANKS);
        libxml_clear_errors();
        libxml_use_internal_errors($previous);

        if (! $ok) {
            throw new DocumentExtractionException('Struktur dokumen tidak valid atau rusak.');
        }

        return $dom;
    }

    public function close(): void
    {
        $this->zip->close();
    }
}