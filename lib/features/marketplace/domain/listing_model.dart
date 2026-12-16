class ListingModel {
  final String id;
  final String title;
  final String subCategory;
  final String ageLabel;
  final String weightLabel;
  final String breed;
  final String gender;
  final String priceText;
  final int priceValue;
  final String location;
  final String province;
  final int distanceKm;
  final String description;
  final String sellerName;
  final String sellerPhone;
  final List<String> images;

  const ListingModel({
    required this.id,
    required this.title,
    required this.subCategory,
    required this.ageLabel,
    required this.weightLabel,
    required this.breed,
    required this.gender,
    required this.priceText,
    required this.priceValue,
    required this.location,
    required this.province,
    required this.distanceKm,
    required this.description,
    required this.sellerName,
    required this.sellerPhone,
    required this.images,
  });
}

const List<ListingModel> mockLivestockListings = [
  ListingModel(
    id: '1',
    title: 'Satılık Simental Düve',
    subCategory: 'Büyükbaş',
    ageLabel: '2 yaşında',
    weightLabel: '450 kg',
    breed: 'Simental',
    gender: 'Dişi',
    priceText: '125.000 TL',
    priceValue: 125000,
    location: 'Konya / Karatay',
    province: 'Konya',
    distanceKm: 12,
    description:
    'Sağlıklı, bakımlı, şap ve brucella aşıları tamdır. Süt verimi yüksek anne hattından gelmektedir. Küpe ve pasaport kayıtları eksiksizdir. Detaylı bilgi ve yerinde görmek için iletişime geçebilirsiniz.',
    sellerName: 'Ahmet Demir',
    sellerPhone: '0532 000 11 22',
    images: [
      'https://images.unsplash.com/photo-1546445317-29f4545e9d53?auto=format&fit=crop&w=900&q=80',
      'https://images.unsplash.com/photo-1500595046743-cd271d694d30?auto=format&fit=crop&w=900&q=80',
      'https://images.unsplash.com/photo-1570042225831-d98fa7577f1e?auto=format&fit=crop&w=900&q=80',
      'https://images.unsplash.com/photo-1527153857715-3908f2bae5e8?auto=format&fit=crop&w=900&q=80',
    ],
  ),
  ListingModel(
    id: '2',
    title: 'Satılık Damızlık Koç',
    subCategory: 'Küçükbaş',
    ageLabel: '1.5 yaşında',
    weightLabel: '80 kg',
    breed: 'Akkaraman',
    gender: 'Erkek',
    priceText: '18.000 TL',
    priceValue: 18000,
    location: 'Erzurum / Aziziye',
    province: 'Erzurum',
    distanceKm: 15,
    description:
    'Yayla ve mera şartlarına dayanıklı, damızlık vasıflı Akkaraman koç. İç ve dış parazit uygulamaları yeni yapılmıştır. Sürü yenileme nedeniyle satılıktır.',
    sellerName: 'Mustafa Kaya',
    sellerPhone: '0533 000 22 33',
    images: [
      'https://images.unsplash.com/photo-1484557985045-edf25e08da73?auto=format&fit=crop&w=900&q=80',
      'https://images.unsplash.com/photo-1511117833895-4b473c0b85d6?auto=format&fit=crop&w=900&q=80',
    ],
  ),
  ListingModel(
    id: '3',
    title: 'Satılık Simental Buzağı',
    subCategory: 'Damızlık',
    ageLabel: '3 aylık',
    weightLabel: '200 kg',
    breed: 'Simental',
    gender: 'Erkek',
    priceText: '32.000 TL',
    priceValue: 32000,
    location: 'Balıkesir / Gönen',
    province: 'Balıkesir',
    distanceKm: 20,
    description:
    'Sütten yeni kesilmiş, yem tüketimi çok iyi, gelişimi hızlı sağlıklı erkek buzağı. Veteriner kontrolünden geçmiştir.',
    sellerName: 'Hasan Çelik',
    sellerPhone: '0535 000 33 44',
    images: [
      'https://images.unsplash.com/photo-1527153857715-3908f2bae5e8?auto=format&fit=crop&w=900&q=80',
      'https://images.unsplash.com/photo-1546445317-29f4545e9d53?auto=format&fit=crop&w=900&q=80',
    ],
  ),
  ListingModel(
    id: '4',
    title: 'Kurbanlık Büyükbaş Tosun',
    subCategory: 'Kurbanlık',
    ageLabel: '2 yaşında',
    weightLabel: '850 kg',
    breed: 'Montofon',
    gender: 'Erkek',
    priceText: '195.000 TL',
    priceValue: 195000,
    location: 'Kars / Susuz',
    province: 'Kars',
    distanceKm: 25,
    description:
    'Doğal besi, arpa ve yonca ağırlıklı beslenmiş, et randımanı yüksek 850 kg canlı ağırlığında kurbanlık tosun. Kapak atmıştır, kurbana tam uygundur.',
    sellerName: 'İbrahim Yıldız',
    sellerPhone: '0536 000 44 55',
    images: [
      'https://images.unsplash.com/photo-1570042225831-d98fa7577f1e?auto=format&fit=crop&w=900&q=80',
      'https://images.unsplash.com/photo-1500595046743-cd271d694d30?auto=format&fit=crop&w=900&q=80',
    ],
  ),
  ListingModel(
    id: '5',
    title: 'Yüksek Verimli Holstein Süt İneği',
    subCategory: 'Süt Hayvanı',
    ageLabel: '3 yaşında',
    weightLabel: '580 kg',
    breed: 'Holstein',
    gender: 'Dişi',
    priceText: '148.000 TL',
    priceValue: 148000,
    location: 'Ankara / Polatlı',
    province: 'Ankara',
    distanceKm: 18,
    description:
    'Günlük ortalama 30 litre süt verimine sahip, 2. buzağısını yeni yapmış uysal süt ineği. Sağım testine açıktır.',
    sellerName: 'Osman Aydın',
    sellerPhone: '0537 000 55 66',
    images: [
      'https://images.unsplash.com/photo-1500595046743-cd271d694d30?auto=format&fit=crop&w=900&q=80',
      'https://images.unsplash.com/photo-1546445317-29f4545e9d53?auto=format&fit=crop&w=900&q=80',
    ],
  ),
  ListingModel(
    id: '6',
    title: 'Besilik Angus Dana (5 Adet)',
    subCategory: 'Besilik',
    ageLabel: '14 aylık',
    weightLabel: '390 kg',
    breed: 'Angus',
    gender: 'Erkek',
    priceText: '98.000 TL',
    priceValue: 98000,
    location: 'Afyonkarahisar / Sandıklı',
    province: 'Afyonkarahisar',
    distanceKm: 30,
    description:
    'Besievinize doğrudan koyabileceğiniz, günlük canlı ağırlık artışı yüksek 5 adet erkek Angus dana. Toplu veya tekli alıma uygundur.',
    sellerName: 'Mehmet Arslan',
    sellerPhone: '0538 000 66 77',
    images: [
      'https://images.unsplash.com/photo-1546445317-29f4545e9d53?auto=format&fit=crop&w=900&q=80',
    ],
  ),
];