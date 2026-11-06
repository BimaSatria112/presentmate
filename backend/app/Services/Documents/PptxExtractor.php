<?php

namespace App\Services\Documents;

use DOMDocument;
use DOMNode;
use DOMXPath;

class PptxExtractor
{
    private const NS_A = 'http://schemas.openxmlformats.org/drawingml/2006/main';
    private const NS_P = 'http://schemas.openxmlformats.org/presentationml/2006/main';
    private const NS_R = 'http://schemas.openxmlformats.org/officeDocument/2006/relationships';
    private const NS_REL = 'http://schemas.openxmlformats.org/package/2006/relationships';

    private const TITLE_PH = "p:nvSpPr/p:nvPr/p:ph[@type='title' or @type='ctrTitle']";
    private const SKIP_PH = "p:nvSpPr/p:nvPr/p:ph[@type='title' or @type='ctrTitle' or @type='sldNum' or @type='ftr' or @type='dt']";

    /** @return array{sections: array<int, array{title: string, text: string}>, warnings: string[]} */
    public function extract(string $path): array
    {
        $pkg = OoxmlPackage::open($path);

        try {
            if (! $pkg->has('[Content_Types].xml') || ! $pkg->has('ppt/presentation.xml')) {
                throw new DocumentExtractionException('File ini bukan dokumen PowerPoint (.pptx) yang valid.');
            }

            $slidePaths = $this->orderedSlidePaths($pkg);
            $max = config('presentmate.max_sections');

            if (count($slidePaths) === 0) {
                throw new DocumentExtractionException('Presentasi tidak memiliki slide.');
            }
            if (count($slidePaths) > $max) {
                throw new DocumentExtractionException(
                    'Presentasi memiliki '.count($slidePaths)." slide. Batas maksimal adalah {$max} slide."
                );
            }

            $sections = [];
            $warnings = [];

            foreach ($slidePaths as $i => $slidePath) {
                $number = $i + 1;
                $dom = $pkg->xml($slidePath);

                if ($dom === null) {
                    $warnings[] = "Slide {$number} tidak dapat dibaca.";
                    continue;
                }

                [$title, $body] = $this->slideText($dom);

                if ($title === '' && $body === '') {
                    $warnings[] = "Slide {$number} tidak memiliki teks (kemungkinan berisi gambar) dan dilewati.";
                    continue;
                }

                $sections[] = [
                    'title' => $title !== '' ? "Slide {$number}: {$title}" : "Slide {$number}",
                    'text' => $body !== '' ? $body : $title,
                ];
            }

            return ['sections' => $sections, 'warnings' => $warnings];
        } finally {
            $pkg->close();
        }
    }

    /** Urutan slide mengikuti presentation.xml, bukan nama file slideN.xml. */
    private function orderedSlidePaths(OoxmlPackage $pkg): array
    {
        $pres = $pkg->xml('ppt/presentation.xml');
        $rels = $pkg->xml('ppt/_rels/presentation.xml.rels');

        if ($pres === null || $rels === null) {
            throw new DocumentExtractionException('Struktur presentasi tidak valid atau rusak.');
        }

        $map = [];
        foreach ($rels->getElementsByTagNameNS(self::NS_REL, 'Relationship') as $rel) {
            $map[$rel->getAttribute('Id')] = $rel->getAttribute('Target');
        }

        $paths = [];
        foreach ($pres->getElementsByTagNameNS(self::NS_P, 'sldId') as $sld) {
            $rid = $sld->getAttributeNS(self::NS_R, 'id');
            if (! isset($map[$rid])) {
                continue;
            }
            $target = ltrim($map[$rid], '/');
            $paths[] = str_starts_with($target, 'ppt/') ? $target : 'ppt/'.$target;
        }

        return $paths;
    }

    /** @return array{0: string, 1: string} [judul, isi] */
    private function slideText(DOMDocument $dom): array
    {
        $xp = new DOMXPath($dom);
        $xp->registerNamespace('a', self::NS_A);
        $xp->registerNamespace('p', self::NS_P);

        $titleParts = [];
        foreach ($xp->query('//p:sp['.self::TITLE_PH.']//a:p') as $p) {
            $t = $this->paragraphText($xp, $p);
            if ($t !== '') {
                $titleParts[] = $t;
            }
        }

        $lines = [];
        foreach ($xp->query('//a:p[not(ancestor::p:sp['.self::SKIP_PH.'])]') as $p) {
            $t = $this->paragraphText($xp, $p);
            if ($t === '') {
                continue;
            }
            $level = (int) $xp->evaluate('string(a:pPr/@lvl)', $p);
            $lines[] = ($level > 0 ? str_repeat('  ', $level - 1).'- ' : '').$t;
        }

        return [implode(' ', $titleParts), implode("\n", $lines)];
    }

    private function paragraphText(DOMXPath $xp, DOMNode $p): string
    {
        $text = '';
        foreach ($xp->query('.//a:t | .//a:br', $p) as $n) {
            $text .= $n->localName === 'br' ? ' ' : $n->textContent;
        }

        return trim((string) preg_replace('/\s+/u', ' ', $text));
    }
}