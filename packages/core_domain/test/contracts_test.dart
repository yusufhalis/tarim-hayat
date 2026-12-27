// Dart tarafındaki sabit değerler veritabanı şemasıyla aynı olmalı. Şema dosyaları
// doğrudan okunur; sunucuya bağlanılmaz.
import 'dart:io';

import 'package:core_domain/core_domain.dart';
import 'package:test/test.dart';

Map<String, List<String>> _sqlEnums() {
  final dir = Directory('../../supabase/migrations');
  final files = [for (final f in dir.listSync()) if (f is File && f.path.endsWith('.sql')) f]..sort((a, b) => a.path.compareTo(b.path));
  final sql = files.map((f) => f.readAsStringSync()).join('\n').replaceAll(RegExp(r'--[^\n]*'), '');
  return {
    for (final m in RegExp(r'create type public\.(\w+) as enum\s*\(([^;]*)\);').allMatches(sql)) m[1]!: [for (final v in RegExp("'([^']+)'").allMatches(m[2]!)) v[1]!],
  };
}

void main() {
  final sql = _sqlEnums();

  test('enum değerleri veritabanındakilerle aynı', () {
    final enums = <String, List<DbEnum>>{
      'region': Region.values,
      'user_role': UserRole.values,
      'verification_type': VerificationType.values,
      'verification_status': VerificationStatus.values,
      'organization_type': OrganizationType.values,
      'org_member_role': OrgRole.values,
      'listing_kind': ListingKind.values,
      'listing_status': ListingStatus.values,
      'price_unit': PriceUnit.values,
      'report_reason': ReportReason.values,
      'message_type': MessageType.values,
      'offer_kind': OfferKind.values,
      'offer_status': OfferStatus.values,
      'herd_group': HerdGroup.values,
      'herd_status': HerdStatus.values,
      'herd_exit': HerdExit.values,
      'herd_event_type': HerdEventType.values,
      'finance_category': HerdFinanceCategory.values,
      'dispute_reason': DisputeReason.values,
      'dispute_status': DisputeStatus.values,
      'escrow_status': EscrowStatus.values,
      'question_topic': QuestionTopic.values,
      'ticket_topic': TicketTopic.values,
      'ticket_status': TicketStatus.values,
    };
    for (final MapEntry(key: name, value: values) in enums.entries) {
      expect(values.map((v) => v.dbValue), unorderedEquals(sql[name]!), reason: name);
    }
    // "Sistem" bildirimleri kapatılamaz, bu yüzden ayarlarda yoktur.
    expect([...NotificationTopic.values.map((t) => t.dbValue), 'system'], unorderedEquals(sql['notification_category']!));
  });

  test('ilan ayrıntısı sözlükleri veritabanındaki seçeneklerin tamamını karşılar', () {
    const labels = {
      'animal_species': ListingLabels.species,
      'animal_class': ListingLabels.animalClass,
      'animal_purpose': ListingLabels.purpose,
      'gender': ListingLabels.gender,
      'machinery_category': ListingLabels.machinery,
      'machine_condition': ListingLabels.condition,
      'drive_type': ListingLabels.driveType,
      'rental_period': ListingLabels.rentalPeriod,
      'feed_group': ListingLabels.feedGroup,
      'feed_type': ListingLabels.feedType,
      'feed_unit': ListingLabels.feedUnit,
      'job_side': ListingLabels.jobSide,
      'job_position': ListingLabels.jobPosition,
      'vet_service': ListingLabels.vetService,
      'vet_provider_type': ListingLabels.vetProvider,
      'transport_type': ListingLabels.transportType,
      'vehicle_type': ListingLabels.vehicle,
    };
    for (final MapEntry(key: name, value: map) in labels.entries) {
      expect(map.keys, unorderedEquals(sql[name]!), reason: name);
    }
    expect(ListingLabels.keyOf(ListingLabels.feedType, 'Mısır Silajı'), 'corn_silage');
    expect(ListingLabels.keyOf(ListingLabels.feedType, 'Yok'), isNull);
  });

  test('sunucudan gelen bilinmeyen değer uygulamayı durdurmaz', () {
    // Sunucu yeni bir değer eklerse eski sürümler çalışmaya devam etmeli.
    expect([ListingKind.fromDb('x'), ListingStatus.fromDb(null), PriceUnit.fromDb('x'), OfferKind.fromDb('x'), OfferStatus.fromDb(null), MessageType.fromDb('x')],
        [ListingKind.other, ListingStatus.active, PriceUnit.total, OfferKind.price, OfferStatus.pending, MessageType.text]);
    expect([HerdGroup.fromDb('x'), HerdStatus.fromDb('x'), HerdEventType.fromDb('x'), ReportReason.fromDb('x'), TicketTopic.fromDb('x'), DisputeReason.fromDb('x')],
        [HerdGroup.other, HerdStatus.healthy, HerdEventType.other, ReportReason.other, TicketTopic.other, DisputeReason.other]);
    expect([Region.tryFromDb('x'), UserRole.tryFromDb('x'), OrganizationType.tryFromDb(null), OrgRole.tryFromDb('x'), HerdExit.tryFromDb(null)], everyElement(isNull));
    expect(() => UserRole.fromDb('x'), throwsArgumentError);
  });
}
