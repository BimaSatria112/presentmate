<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;

class StoreDocumentRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'file' => ['required', 'file', 'max:'.config('presentmate.max_file_kb'), 'extensions:pptx,docx'],
        ];
    }

    public function messages(): array
    {
        $mb = intdiv(config('presentmate.max_file_kb'), 1024);

        return [
            'file.required' => 'Pilih file PPTX atau DOCX terlebih dahulu.',
            'file.file' => 'File gagal diunggah. Silakan coba lagi.',
            'file.uploaded' => 'File gagal diunggah. Periksa koneksi lalu coba lagi.',
            'file.max' => "Ukuran file melebihi batas {$mb} MB.",
            'file.extensions' => 'Format file tidak didukung. Gunakan file .pptx atau .docx.',
        ];
    }
}