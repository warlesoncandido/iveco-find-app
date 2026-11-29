import 'package:iveco_find/src/shared/enums/active_status.dart';
import 'package:iveco_find/src/shared/models/active_summary_model.dart';
import 'package:iveco_find/src/shared/models/kit_ref_model.dart';
import 'package:iveco_find/src/shared/models/ref_model.dart';

export 'package:iveco_find/src/shared/models/kit_ref_model.dart';

class ActiveModel {
  final String id;
  final String codigoInterno;
  final String nome;
  final String? codigoSap;
  final String? numeroSerie;
  final String? patrimonio;
  final RefModel tipoAtivo;
  final RefModel? categoria;
  final RefModel? subcategoria;
  final String? marca;
  final String? modelo;
  final RefModel setor;
  final RefModel localidade;
  final String? responsavel;
  final ActiveStatus status;
  final String dataEntrada;
  final String? dataAquisicao;
  final String? valor;
  final RefModel? fornecedor;
  final int? vidaUtilMeses;
  final DateTime ultimaMovimentacaoEm;
  final RefModel ultimaMovimentacaoPor;
  final int versao;
  final DateTime criadoEm;
  final DateTime atualizadoEm;

  /// O Tipo do Ativo é marcado como Kit: aceita itens associados.
  final bool isKit;

  /// Kits aos quais o Ativo pertence como item, por Código Interno.
  final List<KitRefModel> kits;

  /// Kit que levou o item para fora de Disponível (está em uso por ele).
  final KitRefModel? kitPosse;

  /// Itens associados (só em Kit).
  final List<ActiveSummaryModel> items;

  ActiveModel({
    required this.id,
    required this.codigoInterno,
    required this.nome,
    required this.codigoSap,
    required this.numeroSerie,
    required this.patrimonio,
    required this.tipoAtivo,
    required this.categoria,
    required this.subcategoria,
    required this.marca,
    required this.modelo,
    required this.setor,
    required this.localidade,
    required this.responsavel,
    required this.status,
    required this.dataEntrada,
    required this.dataAquisicao,
    required this.valor,
    required this.fornecedor,
    required this.vidaUtilMeses,
    required this.ultimaMovimentacaoEm,
    required this.ultimaMovimentacaoPor,
    required this.versao,
    required this.criadoEm,
    required this.atualizadoEm,
    this.isKit = false,
    this.kits = const [],
    this.kitPosse,
    this.items = const [],
  });

  bool get isBaixado => status == ActiveStatus.baixado;

  /// Item associado a um ou mais Kits: não se movimenta nem se baixa sozinho.
  bool get isKitItem => kits.isNotEmpty;

  /// Item deste Kit que está em uso por outro Kit (com a posse dele).
  bool isHeldByOtherKit(ActiveSummaryModel item) =>
      item.kitPosse != null && item.kitPosse!.id != id;

  /// Itens que podem acompanhar as movimentações: mesmo Status do Kit e sem
  /// a posse de outro Kit.
  List<ActiveSummaryModel> get itemsSameStatus =>
      items.where((e) => e.status == status && !isHeldByOtherKit(e)).toList();

  /// Itens em uso por outro Kit: não acompanham as movimentações.
  List<ActiveSummaryModel> get itemsHeldByOtherKit =>
      items.where(isHeldByOtherKit).toList();

  /// Itens em Status diferente do Kit (e sem a posse de outro Kit): não
  /// acompanham as movimentações.
  List<ActiveSummaryModel> get itemsDifferentStatus =>
      items.where((e) => e.status != status && !isHeldByOtherKit(e)).toList();

  factory ActiveModel.fromJson(Map<String, dynamic> json) {
    return ActiveModel(
      id: json['id'] as String,
      codigoInterno: json['codigoInterno'] as String,
      nome: json['nome'] as String,
      codigoSap: json['codigoSap'] as String?,
      numeroSerie: json['numeroSerie'] as String?,
      patrimonio: json['patrimonio'] as String?,
      tipoAtivo: RefModel.fromJson(json['tipoAtivo']),
      categoria: json['categoria'] != null
          ? RefModel.fromJson(json['categoria'])
          : null,
      subcategoria: json['subcategoria'] != null
          ? RefModel.fromJson(json['subcategoria'])
          : null,
      marca: json['marca'] as String?,
      modelo: json['modelo'] as String?,
      setor: RefModel.fromJson(json['setor']),
      localidade: RefModel.fromJson(json['localidade']),
      responsavel: json['responsavel'] as String?,
      status: ActiveStatus.fromValue(json['status'] as String),
      dataEntrada: json['dataEntrada'] as String,
      dataAquisicao: json['dataAquisicao'] as String?,
      valor: json['valor'] as String?,
      fornecedor: json['fornecedor'] != null
          ? RefModel.fromJson(json['fornecedor'])
          : null,
      vidaUtilMeses: json['vidaUtilMeses'] as int?,
      ultimaMovimentacaoEm: DateTime.parse(
        json['ultimaMovimentacaoEm'] as String,
      ),
      ultimaMovimentacaoPor: RefModel.fromJson(json['ultimaMovimentacaoPor']),
      versao: json['versao'] as int,
      criadoEm: DateTime.parse(json['criadoEm'] as String),
      atualizadoEm: DateTime.parse(json['atualizadoEm'] as String),
      isKit: json['ehKit'] as bool? ?? false,
      // `kits` desde a API com itens compartilhados; `kit` nas anteriores.
      kits: json['kits'] is List
          ? (json['kits'] as List)
                .map((e) => KitRefModel.fromJson(e as Map<String, dynamic>))
                .toList()
          : [?KitRefModel.maybeFromJson(json['kit'])],
      kitPosse: KitRefModel.maybeFromJson(json['kitPosse']),
      items: ((json['itens'] as List?) ?? const [])
          .map((e) => ActiveSummaryModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}
