<?php

namespace App\Services\Documents;

use DOMDocument;
use DOMElement;
use DOMNode;
use DOMXPath;

class DocxExtractor
{
    private const NS_W = 'http://schemas.openxmlformats.org/wordprocessingml/2006/main';
    private const CHUNK_CHARS = 1500;

    /** @return array{sections: array<int, array{title: string, text: string}>, warnings: string[]} */
    public function extract(string $path): array
    {
        $pkg = OoxmlPackage::open($path);

        try {
            if (! $pkg->has('[Content_Types].xml') || ! $pkg->has('word/document.xml')) {
                throw new DocumentExtractionException('File ini bukan dokumen Word (.docx) yang valid.');
            }

            $doc = $pkg->xml('word/document.xml');
            if ($doc === null) {
                throw new DocumentExtractionException('Dokumen Word kosong atau tidak dapat dibaca.');
            }

            $styleNames = $this->styleNames($pkg->xml('word/styles.xml'));
            $blocks = $this->blocks($doc, $styleNames);

            return $this->group($blocks);
        } finally {
            $pkg->close();
        }
    }

    /** @return array<string, string> styleId => nama style (huruf kecil) */
    private function styleNames(?DOMDocument $styles): array
    {
        $map = [];
        if ($styles === null) {
            return $map;
        }

        $xp = new DOMXPath($styles);
        $xp->registerNamespace('w', self::NS_W);

        foreach ($xp->query('//w:style') as $style) {
            $id = $style->getAttributeNS(self::NS_W, 'styleId');
            if ($id !== '') {
                $map[$id] = strtolower((string) $xp->evaluate('string(w:name/@w:val)', $style));
            }
        }

        return $map;
    }

    /** @return array<int, array{type: string, level: int, text: string}> */
    private function blocks(DOMDocument $doc, array $styleNames): array
    {
        $xp = new DOMXPath($doc);
        $xp->registerNamespace('w', self::NS_W);

        $body = $doc->getElementsByTagNameNS(self::NS_W, 'body')->item(0);
        if ($body === null) {
            throw new DocumentExtractionException('Struktur dokumen Word tidak valid.');
        }

        $blocks = [];

        // Elemen w:sdt (misalnya daftar isi otomatis) sengaja dilewati agar tidak menggandakan isi.
        foreach ($body->childNodes as $node) {
            if (! $node instanceof DOMElement || $node->namespaceURI !== self::NS_W) {
                continue;
            }

            if ($node->localName === 'p') {
                $block = $this->paragraphBlock($xp, $node, $styleNames);
                if ($block !== null) {
                    $blocks[] = $block;
                }
            } elseif ($node->localName === 'tbl') {
                foreach ($xp->query('w:tr', $node) as $row) {
                    $cells = [];
                    foreach ($xp->query('w:tc', $row) as $cell) {
                        $parts = [];
                        foreach ($xp->query('.//w:p', $cell) as $p) {
                            $t = $this->paragraphText($xp, $p);
                            if ($t !== '') {
                                $parts[] = $t;
                            }
                        }
                        $cells[] = implode(' ', $parts);
                    }
                    $line = implode(' | ', array_filter($cells, fn ($c) => $c !== ''));
                    if ($line !== '') {
                        $blocks[] = ['type' => 'text', 'level' => 0, 'text' => $line];
                    }
                }
            }
        }

        return $blocks;
    }

    private function paragraphBlock(DOMXPath $xp, DOMElement $p, array $styleNames): ?array
    {
        $text = $this->paragraphText($xp, $p);
        if ($text === '') {
            return null;
        }

        $styleId = (string) $xp->evaluate('string(w:pPr/w:pStyle/@w:val)', $p);
        $styleName = $styleNames[$styleId] ?? strtolower($styleId);

        $level = null;
        if (preg_match('/^heading\s*(\d)$/', $styleName, $m)) {
            $level = (int) $m[1];
        } else {
            $outline = (string) $xp->evaluate('string(w:pPr/w:outlineLvl/@w:val)', $p);
            if ($outline !== '' && (int) $outline < 9) {
                $level = (int) $outline + 1;
            }
        }

        if ($level !== null) {
            return ['type' => 'heading', 'level' => $level, 'text' => $text];
        }

        $isList = (int) $xp->evaluate('count(w:pPr/w:numPr)', $p) > 0;

        return ['type' => 'text', 'level' => 0, 'text' => ($isList ? '- ' : '').$text];
    }

    private function paragraphText(DOMXPath $xp, DOMNode $p): string
    {
        $text = '';
        foreach ($xp->query('.//w:t | .//w:tab | .//w:br', $p) as $n) {
            $text .= match ($n->localName) {
                't' => $n->textContent,
                'tab' => ' ',
                default => "\n",
            };
        }

        return trim((string) preg_replace('/[ \t]+/', ' ', $text));
    }

    /** @return array{sections: array<int, array{title: string, text: string}>, warnings: string[]} */
    private function group(array $blocks): array
    {
        $levels = [];
        foreach ($blocks as $b) {
            if ($b['type'] === 'heading') {
                $levels[] = $b['level'];
            }
        }

        if ($levels === []) {
            return $this->chunkWithoutHeadings($blocks);
        }

        $splitLevel = min($levels);
        $sections = [];
        $warnings = [];
        $current = null;

        $flush = function () use (&$current, &$sections, &$warnings) {
            if ($current === null) {
                return;
            }
            if ($current['lines'] === []) {
                $warnings[] = "Bagian \"{$current['title']}\" tidak memiliki isi dan dilewati.";
            } else {
                $sections[] = ['title' => $current['title'], 'text' => implode("\n", $current['lines'])];
            }
            $current = null;
        };

        foreach ($blocks as $b) {
            if ($b['type'] === 'heading' && $b['level'] === $splitLevel) {
                $flush();
                $current = ['title' => $b['text'], 'lines' => []];
                continue;
            }

            if ($current === null) {
                $current = ['title' => 'Pembuka dokumen', 'lines' => []];
            }

            $current['lines'][] = $b['type'] === 'heading'
                ? str_repeat('#', min($b['level'], 6)).' '.$b['text']
                : $b['text'];
        }
        $flush();

        return ['sections' => $sections, 'warnings' => $warnings];
    }

    private function chunkWithoutHeadings(array $blocks): array
    {
        $sections = [];
        $buffer = [];
        $length = 0;
        $number = 1;

        foreach ($blocks as $b) {
            $buffer[] = $b['text'];
            $length += mb_strlen($b['text']);

            if ($length >= self::CHUNK_CHARS) {
                $sections[] = ['title' => "Bagian {$number}", 'text' => implode("\n", $buffer)];
                $buffer = [];
                $length = 0;
                $number++;
            }
        }

        if ($buffer !== []) {
            $rest = implode("\n", $buffer);
            if ($sections !== [] && $length < 400) {
                $sections[count($sections) - 1]['text'] .= "\n".$rest;
            } else {
                $sections[] = ['title' => "Bagian {$number}", 'text' => $rest];
            }
        }

        return [
            'sections' => $sections,
            'warnings' => ['Dokumen tidak memiliki heading, sehingga dibagi otomatis berdasarkan panjang teks.'],
        ];
    }
}