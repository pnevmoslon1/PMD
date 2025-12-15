enum DiscountKind { percentage, fixed, bulk }

class Product {
  Product({required this.name, required this.price, required this.stock});

  final String name;
  final double price;
  int stock;

  double get value => price * stock;
}

class DiscountRule<T extends Product> {
  DiscountRule({
    required this.name,
    required this.kind,
    required this.amount,
    required this.isSeasonal,
    bool Function(T product)? predicate,
  }) : predicate = predicate ?? ((_) => true);

  final String name;
  final DiscountKind kind;
  final double amount;
  final bool isSeasonal;
  final bool Function(T product) predicate;

  Future<double> evaluate(T product) async {
    await Future.delayed(const Duration(milliseconds: 150));
    if (!predicate(product)) return 0;

    switch (kind) {
      case DiscountKind.percentage:
        return product.price * amount;
      case DiscountKind.fixed:
        return amount;
      case DiscountKind.bulk:
        // Чем больше запасов, тем больше скидка, но с потолком.
        final factor = (product.stock / 100).clamp(0, 1);
        return product.price * 0.2 * factor;
    }
  }
}

extension DiscountRuleList on List<DiscountRule<Product>> {
  List<DiscountRule<Product>> seasonalOnly() =>
      where((rule) => rule.isSeasonal).toList();

  double totalProjected(Product product) =>
      fold(0, (sum, rule) => sum + (rule.predicate(product) ? rule.amount : 0));
}

Future<void> runFeatureDemo() async {
  final bread = Product(name: 'Хлеб', price: 50.5, stock: 80);
  final cheese = Product(name: 'Сыр', price: 100.0, stock: 35);
  final coffee = Product(name: 'Кофе', price: 543.21, stock: 18);

  final rules = <DiscountRule<Product>>[
    DiscountRule<Product>(
      name: 'Базовая скидка -10%',
      kind: DiscountKind.percentage,
      amount: 0.10,
      isSeasonal: true,
    ),
    DiscountRule<Product>(
      name: 'Скидка 1 у.е. на кофе',
      kind: DiscountKind.fixed,
      amount: 1.0,
      isSeasonal: true,
      predicate: (product) => product.name == 'Кофе',
    ),
    DiscountRule<Product>(
      name: 'Оптовая скидка при запасе > 50',
      kind: DiscountKind.bulk,
      amount: 0, // вычисляется внутри evaluate
      isSeasonal: false,
      predicate: (product) => product.stock > 50,
    ),
  ];

  // Анонимная функция для печати правил.
  rules.forEach((rule) {
    final seasonLabel = rule.isSeasonal ? 'seasonal' : 'regular';
    print('Правило: ${rule.name} ($seasonLabel) тип ${rule.kind}');
  });

  final products = <Product>[bread, cheese, coffee];

  // while: подсчёт общей стоимости запасов до скидок.
  var index = 0;
  var baselineValue = 0.0;
  while (index < products.length) {
    baselineValue += products[index].value;
    index++;
  }
  print('Базовая стоимость запасов: ${baselineValue.toStringAsFixed(2)}');

  final seasonalRules = rules.seasonalOnly();
  print('Сезонные правила: ${seasonalRules.map((r) => r.name).join(', ')}');

  // Применяем скидки к каждому продукту (Future + циклы).
  for (final product in products) {
    var effectivePrice = product.price;
    var totalDiscount = 0.0;

    for (final rule in seasonalRules) {
      final saving = await rule.evaluate(product);
      totalDiscount += saving;
      effectivePrice -= saving;
    }

    final valueBefore = product.value;
    final valueAfter =
        (effectivePrice.clamp(0, double.infinity)) * product.stock;

    print(
      '"${product.name}": скидка ${totalDiscount.toStringAsFixed(2)}, '
      'цена после скидок ${effectivePrice.toStringAsFixed(2)}, '
      'стоимость запасов была ${valueBefore.toStringAsFixed(2)}, '
      'стала ${valueAfter.toStringAsFixed(2)}',
    );
  }
}

