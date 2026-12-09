import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:go_router/go_router.dart';
import 'package:iveco_find/src/core/l10n/locale_controller.dart';
import 'package:iveco_find/src/core/l10n/localized_app.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/core/pais/pais_model.dart';
import 'package:iveco_find/src/modules/home/controllers/home_controller.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/components/supplier_card_component.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/controllers/add_or_edit_supplier_controller.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/controllers/supplier_controller.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/pages/add_or_edit_supplier_page.dart';
import 'package:iveco_find/src/modules/home/pages/supplier/pages/supplier_page.dart';
import 'package:iveco_find/src/shared/models/pagination_model.dart';
import 'package:iveco_find/src/shared/models/supplier_model.dart';
import 'package:iveco_find/src/shared/params/supplier_params.dart';
import 'package:iveco_find/src/shared/repositories/supplier_repository.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import '../helpers/localized_app.dart';
import '../pais/fakes.dart';
import '../user/fakes.dart';

class FakeSupplierRepository implements SupplierRepository {
  final saved = <Map<String, dynamic>>[];
  final updated = <Map<String, dynamic>>[];

  @override
  Future<Either<Failure, bool>> updateSupplier(
    SupplierParams params,
    String id,
  ) async {
    updated.add(params.toJson());
    return const Right(true);
  }

  @override
  Future<Either<Failure, PaginationModel>> getSuppliers({
    required int page,
    String query = '',
  }) async => Right(
    PaginationModel(
      total: 0,
      page: page,
      maxPerPage: 25,
      items: const <SupplierModel>[],
    ),
  );

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, bool>> saveSupplier(SupplierParams params) async {
    saved.add(params.toJson());
    return const Right(true);
  }
}

/// País que não é CNPJ nem CUIT: o app não conhece a máscara.
const _outro = PaisModel(
  codigo: 'XX',
  nome: 'Outro',
  moedaPadrao: 'USD',
  documentoFiscal: 'RUT',
);

void main() {
  late FakeSupplierRepository repo;

  Future<void> enter(PaisModel pais) async {
    final controller = PaisController(
      storage: FakeLocalStorage(),
      repository: FakePaisRepository(paises: [brasil, argentina, _outro]),
    );
    await controller.loadPaises();
    await controller.select(pais);
    GetIt.instance.registerSingleton(controller);
  }

  setUp(() {
    repo = FakeSupplierRepository();
    GetIt.instance.registerSingleton(
      AddOrEditSupplierController(repository: repo),
    );
  });

  tearDown(() => GetIt.instance.reset());

  /// Formulário dentro de um GoRouter (a página faz `context.pop`).
  Future<void> pumpForm(WidgetTester tester, {SupplierModel? supplier}) async {
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (context, state) => Scaffold(
            body: TextButton(
              onPressed: () => context.push('/form'),
              child: const Text('abrir'),
            ),
          ),
        ),
        GoRoute(
          path: '/form',
          builder: (context, state) =>
              AddOrEditSupplierPage(supplier: supplier),
        ),
      ],
    );
    addTearDown(router.dispose);
    await tester.pumpWidget(
      MaterialApp.router(
        locale: const Locale('pt'),
        supportedLocales: LocaleController.supportedLocales,
        localizationsDelegates: LocalizedApp.localizationsDelegates,
        routerConfig: router,
      ),
    );
    await tester.tap(find.text('abrir'));
    await tester.pumpAndSettle();
  }

  Future<void> fill(WidgetTester tester, String document) async {
    await tester.enterText(find.byType(TextFormField).at(0), 'Proveedor SA');
    await tester.enterText(
      find.byKey(const Key('supplier-document')),
      document,
    );
    await tester.enterText(find.byType(TextFormField).at(2), '11987654321');
    await tester.pump();
  }

  testWidgets('país AR: campo CUIT com máscara; envia sem máscara', (
    tester,
  ) async {
    await enter(argentina);
    await pumpForm(tester);

    expect(find.text('CUIT do Fornecedor'), findsOneWidget);
    expect(find.textContaining('CNPJ'), findsNothing);

    await fill(tester, '20123456786');
    expect(find.text('20-12345678-6'), findsOneWidget);

    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();
    expect(repo.saved.single['documentoFiscal'], '20123456786');
    expect(repo.saved.single.containsKey('cnpj'), isFalse);
  });

  testWidgets('editar Fornecedor AR: campo com a máscara do CUIT; envia sem '
      'máscara', (tester) async {
    await enter(argentina);
    await pumpForm(
      tester,
      supplier: SupplierModel(
        id: 's1',
        razaoSocial: 'Proveedor SA',
        documentoFiscal: '20123456786',
        contato: '11987654321',
        ativo: true,
        criadoEm: DateTime(2026),
        atualizadoEm: DateTime(2026),
      ),
    );

    expect(find.text('20-12345678-6'), findsOneWidget);
    await tester.tap(find.text('Editar'));
    await tester.pumpAndSettle();
    expect(repo.updated.single['documentoFiscal'], '20123456786');
    expect(repo.updated.single.containsKey('cnpj'), isFalse);
  });

  testWidgets('lista: com AR, a busca fala em CUIT', (tester) async {
    await enter(argentina);
    GetIt.instance.registerSingleton(SupplierController(repository: repo));
    GetIt.instance.registerSingleton(
      HomeController(
        authRepository: FakeAuthRepository(),
        storage: FakeLocalStorage(),
      ),
    );
    await tester.pumpWidget(localizedApp(home: const SupplierPage()));
    await tester.pumpAndSettle();
    expect(
      find.text('Pesquisar fornecedor (razão social ou CUIT)'),
      findsOneWidget,
    );
  });

  testWidgets('país AR: CUIT com DV errado mostra "CUIT inválido."', (
    tester,
  ) async {
    await enter(argentina);
    await pumpForm(tester);
    await fill(tester, '20123456787');
    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();
    expect(find.text('CUIT inválido.'), findsOneWidget);
    expect(repo.saved, isEmpty);
  });

  testWidgets('país AR: CUIT com prefixo inválido mostra "CUIT inválido."', (
    tester,
  ) async {
    await enter(argentina);
    await pumpForm(tester);
    await fill(tester, '21123456782');
    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();
    expect(find.text('CUIT inválido.'), findsOneWidget);
  });

  testWidgets('país BR: CNPJ alfanumérico aceito; DV errado recusado', (
    tester,
  ) async {
    await enter(brasil);
    await pumpForm(tester);
    expect(find.text('CNPJ do Fornecedor'), findsOneWidget);

    await fill(tester, '12abc34501de36');
    expect(find.text('12.ABC.345/01DE-36'), findsOneWidget);
    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();
    expect(find.text('CNPJ inválido.'), findsOneWidget);

    await tester.enterText(
      find.byKey(const Key('supplier-document')),
      '12abc34501de35',
    );
    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();
    expect(repo.saved.single['documentoFiscal'], '12ABC34501DE35');
  });

  testWidgets('tipo desconhecido: rótulo é o tipo, sem máscara nem validação', (
    tester,
  ) async {
    await enter(_outro);
    await pumpForm(tester);
    expect(find.text('RUT do Fornecedor'), findsOneWidget);

    await fill(tester, '76.086.428-5');
    expect(find.text('76.086.428-5'), findsOneWidget);
    await tester.tap(find.text('Cadastrar'));
    await tester.pumpAndSettle();
    expect(repo.saved.single['documentoFiscal'], '760864285');
  });

  testWidgets('card mostra o documento com a máscara do país; sem documento, '
      'não mostra nada', (tester) async {
    await enter(argentina);
    SupplierModel supplier(String? doc) => SupplierModel(
      id: 's1',
      razaoSocial: 'Proveedor SA',
      documentoFiscal: doc,
      contato: '',
      ativo: true,
      criadoEm: DateTime(2026),
      atualizadoEm: DateTime(2026),
    );
    await tester.pumpWidget(
      localizedApp(
        home: Scaffold(
          body: Column(
            children: [
              SupplierCardComponent(item: supplier('20123456786'), onTap: null),
              SupplierCardComponent(item: supplier(null), onTap: null),
            ],
          ),
        ),
      ),
    );
    expect(find.text('20-12345678-6'), findsOneWidget);
    expect(find.text('Proveedor SA'), findsNWidgets(2));
  });

  test('SupplierModel lê documentoFiscal (nullable)', () {
    final json = {
      'id': 's1',
      'razaoSocial': 'X',
      'documentoFiscal': null,
      'contato': 'c',
      'ativo': true,
      'criadoEm': '2026-01-01T00:00:00Z',
      'atualizadoEm': '2026-01-01T00:00:00Z',
    };
    expect(SupplierModel.fromJson(json).documentoFiscal, isNull);
    json['documentoFiscal'] = '20123456786';
    expect(SupplierModel.fromJson(json).documentoFiscal, '20123456786');
  });
}
