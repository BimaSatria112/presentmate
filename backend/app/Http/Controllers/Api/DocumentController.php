<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Http\Requests\StoreDocumentRequest;
use App\Http\Resources\DocumentResource;
use App\Http\Resources\SectionResource;
use App\Http\Traits\ApiResponse;
use App\Models\Document;
use App\Services\DocumentService;
use App\Services\Documents\DocumentExtractionException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

class DocumentController extends Controller
{
    use ApiResponse;

    public function __construct(private DocumentService $service)
    {
    }

    public function store(StoreDocumentRequest $request): JsonResponse
    {
        try {
            $document = $this->service->createFromUpload($request->user(), $request->file('file'));
        } catch (DocumentExtractionException $e) {
            return $this->error($e->getMessage(), 422);
        } catch (\Throwable $e) {
            report($e);

            return $this->error('Dokumen gagal diproses. Silakan coba file lain.', 500);
        }

        return $this->success([
            'document' => DocumentResource::make($document)->resolve(),
            'sections' => SectionResource::collection($document->sections)->resolve(),
        ], 'Dokumen berhasil dibaca.', 201);
    }

    public function index(Request $request): JsonResponse
    {
        $page = $request->user()->documents()->latest()->latest('id')->paginate(20);

        return $this->success([
            'items' => DocumentResource::collection($page->getCollection())->resolve(),
            'pagination' => [
                'current_page' => $page->currentPage(),
                'last_page' => $page->lastPage(),
                'total' => $page->total(),
            ],
        ]);
    }

    public function show(Request $request, int $id): JsonResponse
    {
        $document = $this->findOwned($request, $id);

        return $this->success(['document' => DocumentResource::make($document)->resolve()]);
    }

    public function sections(Request $request, int $id): JsonResponse
    {
        $document = $this->findOwned($request, $id);

        return $this->success([
            'document' => DocumentResource::make($document)->resolve(),
            'sections' => SectionResource::collection($document->sections)->resolve(),
        ]);
    }

    public function destroy(Request $request, int $id): JsonResponse
    {
        $document = $this->findOwned($request, $id);

        // Proses yang menggantung lebih dari 15 menit tidak lagi dianggap aktif.
        $busy = $document->generationRuns()
            ->whereIn('status', ['queued', 'processing'])
            ->where('created_at', '>', now()->subMinutes(15))
            ->exists();

        if ($busy) {
            return $this->error('Dokumen sedang diproses. Tunggu hingga selesai sebelum menghapus.', 409);
        }

        $document->delete();

        return $this->success(null, 'Dokumen berhasil dihapus.');
    }

    /** Hanya mengembalikan dokumen milik pengguna yang login, selain itu 404. */
    private function findOwned(Request $request, int $id): Document
    {
        return $request->user()->documents()->findOrFail($id);
    }
}