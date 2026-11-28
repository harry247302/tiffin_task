double _num(dynamic v) => v is num ? v.toDouble() : double.parse(v.toString());

const dayNames = ['Monday', 'Tuesday', 'Wednesday', 'Thursday', 'Friday', 'Saturday', 'Sunday'];
const mealTypes = ['breakfast', 'lunch', 'dinner'];
const planTypes = ['veg', 'non_veg', 'jain', 'mixed'];

String label(String s) =>
    s.split('_').map((w) => w.isEmpty ? w : w[0].toUpperCase() + w.substring(1)).join(' ');

class User {
  final int id;
  final String name;
  final String email;
  final bool isAdmin;
  User({required this.id, required this.name, required this.email, this.isAdmin = false});
  factory User.fromJson(Map<String, dynamic> j) =>
      User(id: j['id'], name: j['name'], email: j['email'], isAdmin: j['is_admin'] == true);
}

class Plan {
  final int id;
  final int providerId;
  final String name;
  final String? description;
  final String planType;
  final int mealsPerDay;
  final int durationDays;
  final double price;
  final bool isActive;

  Plan({
    required this.id,
    required this.providerId,
    required this.name,
    this.description,
    required this.planType,
    required this.mealsPerDay,
    required this.durationDays,
    required this.price,
    required this.isActive,
  });

  factory Plan.fromJson(Map<String, dynamic> j) => Plan(
        id: j['id'],
        providerId: j['provider_id'],
        name: j['name'],
        description: j['description'],
        planType: j['plan_type'],
        mealsPerDay: j['meals_per_day'],
        durationDays: j['duration_days'],
        price: _num(j['price']),
        isActive: j['is_active'],
      );
}

class MenuItem {
  final int id;
  final int planId;
  final int dayOfWeek;
  final String mealType;
  final String itemName;
  final String? description;

  MenuItem({
    required this.id,
    required this.planId,
    required this.dayOfWeek,
    required this.mealType,
    required this.itemName,
    this.description,
  });

  factory MenuItem.fromJson(Map<String, dynamic> j) => MenuItem(
        id: j['id'],
        planId: j['plan_id'],
        dayOfWeek: j['day_of_week'],
        mealType: j['meal_type'],
        itemName: j['item_name'],
        description: j['description'],
      );
}

class Subscription {
  final int id;
  final int planId;
  final int userId;
  final String status;
  final DateTime startDate;
  final DateTime endDate;
  final String deliveryAddress;
  final double totalAmount;
  final String? cancelReason;
  final int? renewedFromId;
  final Plan plan;

  Subscription({
    required this.id,
    required this.planId,
    required this.userId,
    required this.status,
    required this.startDate,
    required this.endDate,
    required this.deliveryAddress,
    required this.totalAmount,
    this.cancelReason,
    this.renewedFromId,
    required this.plan,
  });

  factory Subscription.fromJson(Map<String, dynamic> j) => Subscription(
        id: j['id'],
        planId: j['plan_id'],
        userId: j['user_id'],
        status: j['status'],
        startDate: DateTime.parse(j['start_date']),
        endDate: DateTime.parse(j['end_date']),
        deliveryAddress: j['delivery_address'],
        totalAmount: _num(j['total_amount']),
        cancelReason: j['cancel_reason'],
        renewedFromId: j['renewed_from_id'],
        plan: Plan.fromJson(j['plan']),
      );
}

class Delivery {
  final int id;
  final int subscriptionId;
  final DateTime deliveryDate;
  final String mealType;
  final String status;
  final DateTime? deliveredAt;
  final String? notes;

  Delivery({
    required this.id,
    required this.subscriptionId,
    required this.deliveryDate,
    required this.mealType,
    required this.status,
    this.deliveredAt,
    this.notes,
  });

  factory Delivery.fromJson(Map<String, dynamic> j) => Delivery(
        id: j['id'],
        subscriptionId: j['subscription_id'],
        deliveryDate: DateTime.parse(j['delivery_date']),
        mealType: j['meal_type'],
        status: j['status'],
        deliveredAt: j['delivered_at'] == null ? null : DateTime.parse(j['delivered_at']).toLocal(),
        notes: j['notes'],
      );
}
