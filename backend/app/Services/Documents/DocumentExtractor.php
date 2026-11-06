<?php

namespace App\Services\Documents;

class DocumentExtractor
{
    public function __construct(
        private PptxExtractor $pptx,
        private DocxExtractor $docx,
    ) {
    }

    /** @return array{sections: array<int, array{title: string, text: string}>, warnings: string[]} */
    public function extract(string $path, string $type): array
    {
        $result = match ($type) {
            'pptx' => $this->pptx->extract($path),
            'docx' => $this->docx->extract($path),
            default => throw new DocumentExtractionException('Format file tidak didukung. Gunakan file .pptx atau .docx.'),
        };

        $sections = $result['sections'];
        $total = array_sum(array_map(fn ($s) => mb_strlen($s['text']), $sections));

        if ($sections === [] || $total < config('presentmate.min_chars')) {
            throw new DocumentExtractionException(
                'Dokumen tidak memiliki teks yang dapat dibaca, sehingga naskah tidak dapat dibuat. '
                .'Teks di dalam gambar atau hasil scan belum didukung.'
            );
        }

        $maxSections = config('presentmate.max_sections');
        if (count($sections) > $maxSections) {
            throw new DocumentExtractionException(
                'Dokumen memiliki '.count($sections)." bagian. Batas maksimal adalah {$maxSections} bagian."
            );
        }

        $maxChars = config('presentmate.max_chars');
        if ($total > $maxChars) {
            throw new DocumentExtractionException(
                'Teks dokumen terlalu panjang ('.number_format($total, 0, ',', '.').' karakter). '
                .'Batas maksimal adalah '.number_format($maxChars, 0, ',', '.').' karakter.'
            );
        }

        return $result;
    }
}