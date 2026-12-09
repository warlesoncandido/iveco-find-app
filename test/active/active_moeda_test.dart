import 'package:dartz/dartz.dart';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:get_it/get_it.dart';
import 'package:iveco_find/l10n/app_localizations_pt.dart';
import 'package:iveco_find/src/core/pais/pais_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_attachments_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/active_details_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/controllers/add_or_edit_active_controller.dart';
import 'package:iveco_find/src/modules/home/pages/actives/pages/active_details_page.dart';
import 'package:iveco_find/src/modules/home/pages/actives/pages/add_or_edit_active_page.dart';
import 'package:iveco_find/src/shared/models/active_history_model.dart';
import 'package:iveco_find/src/shared/models/active_model.dart';
import 'package:iveco_find/src/shared/models/location_model.dart';
import 'package:iveco_find/src/shared/models/ref_model.dart';
import 'package:iveco_find/src/shared/models/supplier_model.dart';
import 'package:iveco_find/src/shared/models/type_model.dart';
import 'package:iveco_find/src/shared/params/active_params.dart';
import 'package:iveco_find/src/shared/repositories/active_repository.dart';
import 'package:iveco_find/src/shared/repositories/location_repository.dart';
import 'package:iveco_find/src/shared/repositories/section_repository.dart';
import 'package:iveco_find/src/shared/repositories/supplier_repository.dart';
import 'package:iveco_find/src/shared/repositories/types_repository.dart';
import 'package:iveco_find/src/shared/utils/behaviour_page.dart';
import 'package:iveco_find/src/shared/utils/failure.dart';

import '../helpers/localized_app.dart';
import '../pais/fakes.dart';
import '../user/fakes.dart';

Map<String, dynamic> _ref(String id, String nome) => {
  'id': id,
  'nome': nome,
  'ativo': true,
};

Map<String, dynamic> _activeJson({String? valor, String? moeda}) => {
  'id': 'a1',
  'codigoInterno': 'FER-000001',
  'nome': 'Furadeira',
  'tipoAtivo': _ref('t1', 'Ferramenta'),
  'setor': _ref('s1', 'Almoxarifado'),
  'localidade': _ref('l1', 'Sete Lagoas'),
  'status': 'DISPONIVEL',
  'dataEntrada': '2026-01-10',
  'valor': valor,
  'moeda': moeda,
  'ultimaMovimentacaoEm': '2026-01-10T12:00:00Z',
  'ultimaMovimentacaoPor': _ref('u1', 'Maria'),
  'versao': 3,
  'criadoEm': '2026-01-10T12:00:00Z',
  'atualizadoEm': '2026-01-10T12:00:00Z',
};

class _FakeActiveRepository implements ActiveRepository {
  final sent = <Map<String, dynamic>>[];

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, ActiveModel>> saveActive(ActiveParams params) async {
    sent.add(params.toJson());
    return Right(ActiveModel.fromJson(_activeJson()));
  }

  @override
  Future<Either<Failure, ActiveModel>> updateActive(
    ActiveParams params,
    String id,
  ) async {
    sent.add(params.toJson());
    return Right(ActiveModel.fromJson(_activeJson()));
  }
}

class _FakeTypesRepository implements TypesRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, List<TypeModel>>> getSelectableTypes() async =>
      const Right([]);
}

class _FakeSupplierRepository implements SupplierRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, List<SupplierModel>>> getSelectableSuppliers() async =>
      const Right([]);
}

class _FakeLocationRepository implements LocationRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);

  @override
  Future<Either<Failure, List<LocationModel>>> getSelectableLocations() async =>
      const Right([]);
}

class _FakeSectionRepository implements SectionRepository {
  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

/// Ficha já carregada com o Ativo dado, sem chamar a API.
class _LoadedDetailsController extends ActiveDetailsController {
  final ActiveModel loaded;

  _LoadedDetailsController(this.loaded)
    : super(
        repository: _FakeActiveRepository(),
        storage: FakeLocalStorage(),
        typesRepository: _FakeTypesRepository(),
      );

  @override
  Future<void> init(String id) async {
    active = loaded;
    behaviourPage = Behaviour.success;
    notifyListeners();
  }

  @override
  Future<void> load() async {}
}

class _FakeAttachmentsController extends Fake
    implements ActiveAttachmentsController {
  @override
  Future<void> init(String id) async {}
}

void main() {
  late PaisController pais;
  late _FakeActiveRepository repo;
  late AddOrEditActiveController controller;

  setUp(() async {
    pais = PaisController(
      storage: FakeLocalStorage(),
      repository: FakePaisRepository(),
    );
    await pais.loadPaises();
    GetIt.instance.registerSingleton(pais);
    repo = _FakeActiveRepository();
    controller = AddOrEditActiveController(
      repository: repo,
      typesRepository: _FakeTypesRepository(),
      locationRepository: _FakeLocationRepository(),
      sectionRepository: _FakeSectionRepository(),
      supplierRepository: _FakeSupplierRepository(),
    );
    GetIt.instance.registerSingleton(controller);
  });

  tearDown(() => GetIt.instance.reset());

  Future<void> save() => controller.saveActive(
    onSuccess: (_) {},
    onError: (m) => fail('erro inesperado: $m'),
  );

  group('controller', () {
    test(
      'novo Ativo no país AR: moeda pré-marcada ARS; envia valor e moeda',
      () async {
        await pais.select(argentina);
        await controller.init(null);
        expect(controller.currency, 'ARS');

        controller.nameController.text = 'Taladro';
        controller.type = RefModel(id: 't1', nome: 'Ferramenta', ativo: true);
        controller.section = RefModel(id: 's1', nome: 'Depósito', ativo: true);
        controller.valueController.text = r'$ 1.234,50';
        await save();

        expect(repo.sent.single['valor'], '1234.50');
        expect(repo.sent.single['moeda'], 'ARS');
      },
    );

    test('moeda editável: trocar refaz o símbolo, sem converter', () async {
      await pais.select(argentina);
      await controller.init(null);
      controller.valueController.text = r'$ 10,00';
      controller.changeCurrency('USD');
      expect(controller.valueController.text, r'US$ 10,00');
    });

    test('novo Ativo sem valor: não envia moeda', () async {
      await pais.select(brasil);
      await controller.init(null);
      controller.nameController.text = 'Furadeira';
      controller.type = RefModel(id: 't1', nome: 'Ferramenta', ativo: true);
      await save();
      expect(repo.sent.single['valor'], isNull);
      expect(repo.sent.single.containsKey('moeda'), isFalse);
    });

    test('editar Ativo USD no país BR: moeda USD e campo com US\$', () async {
      await pais.select(brasil);
      await controller.init(
        ActiveModel.fromJson(_activeJson(valor: '1234.50', moeda: 'USD')),
      );
      expect(controller.currency, 'USD');
      expect(controller.valueController.text, r'US$ 1.234,50');

      await save();
      expect(repo.sent.single['valor'], '1234.50');
      expect(repo.sent.single['moeda'], 'USD');
    });

    test('limpar o valor na edição: PATCH valor null, sem moeda', () async {
      await pais.select(brasil);
      await controller.init(
        ActiveModel.fromJson(_activeJson(valor: '99.00', moeda: 'BRL')),
      );
      controller.valueController.clear();
      await save();
      expect(repo.sent.single.containsKey('valor'), isTrue);
      expect(repo.sent.single['valor'], isNull);
      expect(repo.sent.single.containsKey('moeda'), isFalse);
    });

    test(
      'depois de trocar de país, o cadastro novo usa a moedaPadrao dele',
      () async {
        await pais.select(brasil);
        await controller.init(null);
        expect(controller.currency, 'BRL');

        await pais.switchTo(argentina);
        controller.clearFields();
        await controller.init(null);
        expect(controller.currency, 'ARS');
      },
    );
  });

  group('página', () {
    DropdownButtonFormField<String> currencyField(WidgetTester tester) =>
        tester.widget<DropdownButtonFormField<String>>(
          find.descendant(
            of: find.byKey(const Key('active-currency')),
            matching: find.byType(DropdownButtonFormField<String>),
          ),
        );

    Future<void> pump(WidgetTester tester, ActiveModel? active) async {
      tester.view.physicalSize = const Size(1200, 2000);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        localizedApp(home: AddOrEditActivePage(active: active)),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('novo Ativo no país AR: seletor de moeda pré-marcado ARS', (
      tester,
    ) async {
      await pais.select(argentina);
      await pump(tester, null);
      expect(find.text('Moeda'), findsOneWidget);
      expect(currencyField(tester).initialValue, 'ARS');

      await tester.enterText(find.byKey(const Key('active-value')), '123450');
      await tester.pump();
      expect(find.text(r'$ 1.234,50'), findsOneWidget);
    });

    testWidgets('editar Ativo USD no país BR: campo com US\$ e moeda USD', (
      tester,
    ) async {
      await pais.select(brasil);
      await pump(
        tester,
        ActiveModel.fromJson(_activeJson(valor: '1234.50', moeda: 'USD')),
      );
      expect(currencyField(tester).initialValue, 'USD');
      expect(find.text(r'US$ 1.234,50'), findsOneWidget);
    });
  });

  testWidgets('ficha: Valor com o símbolo da moeda do Ativo (USD no país BR)', (
    tester,
  ) async {
    await pais.select(brasil);
    GetIt.instance.registerSingleton<ActiveDetailsController>(
      _LoadedDetailsController(
        ActiveModel.fromJson(_activeJson(valor: '1234.50', moeda: 'USD')),
      ),
    );
    GetIt.instance.registerSingleton<ActiveAttachmentsController>(
      _FakeAttachmentsController(),
    );
    tester.view.physicalSize = const Size(1200, 3000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      localizedApp(home: const ActiveDetailsPage(id: 'a1')),
    );
    await tester.pump();

    expect(find.text(r'US$ 1.234,50'), findsOneWidget);
    expect(find.textContaining(r'R$'), findsNothing);
  });

  test('ActiveModel lê a moeda', () {
    final model = ActiveModel.fromJson(
      _activeJson(valor: '10.00', moeda: 'ARS'),
    );
    expect(model.moeda, 'ARS');
    expect(ActiveModel.fromJson(_activeJson()).moeda, isNull);
  });

  test('Histórico: moeda com rótulo "Moeda" e o código; valor sem símbolo', () {
    final l = AppLocalizationsPt();
    final moeda = HistoryChangeModel.fromJson({
      'campo': 'moeda',
      'antes': 'BRL',
      'depois': 'USD',
    });
    expect(moeda.label(l), 'Moeda');
    expect(moeda.formattedBefore(l), 'BRL');
    expect(moeda.formattedAfter(l), 'USD');

    final valor = HistoryChangeModel.fromJson({
      'campo': 'valor',
      'antes': '1234.50',
      'depois': null,
    });
    expect(valor.formattedBefore(l), '1.234,50');
    expect(valor.formattedAfter(l), '—');
  });
}
