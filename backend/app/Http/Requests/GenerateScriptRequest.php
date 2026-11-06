<?php

namespace App\Http\Requests;

use Illuminate\Foundation\Http\FormRequest;
use Illuminate\Validation\Rule;

class GenerateScriptRequest extends FormRequest
{
    public function authorize(): bool
    {
        return true;
    }

    public function rules(): array
    {
        return [
            'style' => ['required', 'string', Rule::in(config('presentmate.ai.styles'))],
            'target_minutes' => ['required', 'integer', 'between:1,60'],
        ];
    }

    public function messages(): array
    {
        return [
            'style.required' => 'Pilih gaya bahasa naskah.',
            'style.in' => 'Gaya bahasa tidak dikenali.',
            'target_minutes.required' => 'Tentukan target durasi presentasi.',
            'target_minutes.integer' => 'Durasi harus berupa angka menit.',
            'target_minutes.between' => 'Durasi harus antara 1 sampai 60 menit.',
        ];
    }
}