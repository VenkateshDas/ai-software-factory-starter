// In-memory store seeded with realistic pre-migration users and multi-tenant orders.

export function createStore(initialData = null) {
  const users = initialData?.users
    ? structuredClone(initialData.users)
    : [
        { id: "u_alice", email: "alice@example.com", full_name: "Ada Lovelace" },
        { id: "u_bob", email: "bob@example.com", full_name: "Alan Turing" }
      ];

  const orders = initialData?.orders
    ? structuredClone(initialData.orders)
    : [
        { id: "ord_alice_1", userId: "u_alice", item: "Pro Plan", amountCents: 2900, createdAt: "2026-11-15" },
        { id: "ord_alice_2", userId: "u_alice", item: "Add-on Seats", amountCents: 1500, createdAt: "2026-12-05" },
        { id: "ord_bob_1", userId: "u_bob", item: "Enterprise Plan", amountCents: 9900, createdAt: "2026-12-01" }
      ];

  const sessions = new Map();

  return {
    users,
    orders,
    sessions,
    findUserByEmail(email) {
      return users.find((u) => u.email === email) || null;
    },
    findUserById(id) {
      return users.find((u) => u.id === id) || null;
    },
    listOrdersForUser(userId) {
      return orders.filter((o) => o.userId === userId);
    },
    findOrderById(orderId) {
      return orders.find((o) => o.id === orderId) || null;
    }
  };
}
