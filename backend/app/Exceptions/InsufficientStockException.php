<?php

namespace App\Exceptions;

use RuntimeException;

class InsufficientStockException extends RuntimeException
{
    public function __construct(string $message = 'Not enough stock.', public readonly ?int $variantId = null, public readonly int $available = 0)
    {
        parent::__construct($message);
    }
}
