<?php

namespace App\Exceptions;

use RuntimeException;

/** A request that is valid in shape but breaks a store rule; rendered as HTTP 422. */
class BusinessRuleException extends RuntimeException
{
    public function __construct(string $message, public readonly array $errors = [])
    {
        parent::__construct($message);
    }
}
