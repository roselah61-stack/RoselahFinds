<?php

namespace App\Http\Controllers\Api\V1;

use App\Http\Controllers\Controller;
use App\Http\Requests\Api\AddressRequest;
use App\Http\Resources\AddressResource;
use App\Models\Address;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

class AddressController extends Controller
{
    public function index(Request $request): JsonResponse
    {
        $addresses = $request->user()->addresses()->with('deliveryZone')->orderByDesc('is_default')->latest()->get();

        return response()->json(['data' => AddressResource::collection($addresses)]);
    }

    public function store(AddressRequest $request): JsonResponse
    {
        $user = $request->user();
        $address = DB::transaction(function () use ($user, $request) {
            $makeDefault = $request->boolean('is_default') || ! $user->addresses()->exists();
            if ($makeDefault) {
                $user->addresses()->update(['is_default' => false]);
            }
            $address = $user->addresses()->make($request->validated());
            $address->is_default = $makeDefault;
            $address->save();

            return $address;
        });

        return (new AddressResource($address->load('deliveryZone')))->response()->setStatusCode(201);
    }

    public function update(AddressRequest $request, Address $address): AddressResource
    {
        $this->authorize('update', $address);
        DB::transaction(function () use ($request, $address) {
            if ($request->boolean('is_default')) {
                $address->user->addresses()->whereKeyNot($address->id)->update(['is_default' => false]);
            }
            $address->update($request->validated());
        });

        return new AddressResource($address->fresh('deliveryZone'));
    }

    public function destroy(Address $address): JsonResponse
    {
        $this->authorize('delete', $address);
        $wasDefault = $address->is_default;
        $user = $address->user;
        $address->delete();
        if ($wasDefault) {
            $user->addresses()->latest()->first()?->update(['is_default' => true]);
        }

        return response()->json(['message' => 'Address removed.']);
    }
}
