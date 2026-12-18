<?php

namespace App\Enums;

enum InventoryMovementType: string
{
    case Receive = 'receive';
    case Adjust = 'adjust';
    case Reserve = 'reserve';
    case Release = 'release';
    case Sale = 'sale';
    case Return = 'return';
}
