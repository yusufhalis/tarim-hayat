import 'package:core_domain/core_domain.dart';
import 'package:riverpod/riverpod.dart';
import 'package:supabase/supabase.dart';
import 'package:uuid/uuid.dart';

import '../backend/json.dart';
import '../backend/providers.dart';
import '../backend/rpc.dart';
import '../profile/profile_mappers.dart';
import '../trust/trust_repository.dart';

/// Destek talebi belgesi.
SupportTicket ticketFromJson(JsonMap j) => SupportTicket(
      id: j.str('id'),
      publicNo: j.integer('public_no'),
      topic: TicketTopic.fromDb(j.strOrNull('topic')),
      status: TicketStatus.fromDb(j.strOrNull('status')),
      isLive: j.boolean('is_live'),
      preview: j.strOrNull('preview'),
      contactName: j.strOrNull('contact_name'),
      contact: j.strOrNull('contact'),
      user: sellerOrNull(j.mapOrNull('user')),
      messages: j.listOf('messages', threadMessageFromJson),
      createdAt: j.time('created_at'),
    );

/// Yardım merkezi.
class SupportRepository {
  /// Depoyu oluşturur.
  SupportRepository(this._db);

  final SupabaseClient _db;

  /// Herkese açık ayarlar.
  Future<AppConfig> appConfig() async {
    final j = await _db.callMap('app_config');
    String? text(String key) => (j.strOrNull(key)?.trim().isEmpty ?? true) ? null : j.str(key).trim();
    return AppConfig(escrowEnabled: j.boolean('escrow_enabled'), supportEmail: text('support_email'), supportPhone: text('support_phone'), supportHours: text('support_hours'));
  }

  /// Sık sorulan sorular.
  Future<List<Faq>> faqs() async => [for (final j in await _db.callList('list_faqs')) (id: j.str('id'), question: j.str('question'), answer: j.str('answer'))];

  /// Talep açar; üye olmayanlar [contact] (e-posta ya da telefon) verir. Aynı
  /// [clientId] ile yeniden deneme ikinci talep açmaz.
  Future<SupportTicket> create({required TicketTopic topic, required String body, bool isLive = false, String? contactName, String? contact, String? clientId}) async => ticketFromJson(await _db.callMap('create_ticket', {
        'p': compact({'topic': topic.dbValue, 'body': body, 'is_live': isLive, 'contact_name': contactName, 'contact': contact, 'client_id': clientId ?? const Uuid().v4()}),
      }));

  /// Taleplerim.
  Future<List<SupportTicket>> tickets() async => (await _db.callList('my_tickets')).map(ticketFromJson).toList();

  /// Talep sayfası.
  Future<SupportTicket> ticket(String id) async => ticketFromJson(await _db.callMap('get_ticket', {'p_id': id}));

  /// Mesaj ekler.
  Future<void> reply(String id, String body) => _db.call<void>('reply_ticket', {'p_id': id, 'p_body': body});

  /// Talebi kapatır.
  Future<void> close(String id) => _db.call<void>('close_ticket', {'p_id': id});
}

/// Destek deposu.
final supportRepositoryProvider = Provider<SupportRepository>((ref) => SupportRepository(ref.watch(supabaseClientProvider)));

/// Herkese açık ayarlar.
final appConfigProvider = FutureProvider<AppConfig>((ref) => ref.watch(supportRepositoryProvider).appConfig());

/// Sık sorulan sorular.
final faqsProvider = FutureProvider<List<Faq>>((ref) => ref.watch(supportRepositoryProvider).faqs());

/// Taleplerim.
final ticketsProvider = FutureProvider.autoDispose<List<SupportTicket>>((ref) async {
  if (ref.watch(currentUserIdProvider) == null) return const [];
  ref.refreshOn(const ['notification.new']);
  return ref.watch(supportRepositoryProvider).tickets();
});

/// Talep sayfası.
final ticketProvider = FutureProvider.autoDispose.family<SupportTicket, String>((ref, id) {
  ref.refreshOn(const ['notification.new']);
  return ref.watch(supportRepositoryProvider).ticket(id);
});
