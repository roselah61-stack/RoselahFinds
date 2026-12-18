<?php

namespace App\Policies;

use App\Models\Order;
use App\Models\User;

class OrderPolicy
{
    /** Dashboard: staff and admins see all orders. */
    public function viewAny(User $user): bool
    {
        return $user->isStaff();
    }

    public function view(User $user, Order $order): bool
    {
        return $user->isStaff();
    }

    public function update(User $user, Order $order): bool
    {
        return $user->isStaff();
    }

    /** Mobile API: a customer may only ever see their own orders (staff included). */
    public function viewOwn(User $user, Order $order): bool
    {
        return $order->user_id === $user->id;
    }
}
