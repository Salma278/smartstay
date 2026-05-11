/*
 *  Hedha fichier men module admin (data/domain/presentation), y5adem logique gestion admin.
 */
// Couche data admin: transforme les reponses API/locales en objets utiles pour l'application.
import 'package:smartstay/admin/domain/entities/admin_dashboard_data.dart';
import 'package:smartstay/admin/domain/repositories/admin_dashboard_repository.dart';

// Version locale du dashboard (utile pour mock/dev sans API).
class LocalAdminDashboardRepository implements AdminDashboardRepository {
  const LocalAdminDashboardRepository();

  @override
  AdminDashboardData buildDashboardData({
    required List<AdminPropertyData> produits,
    required List<Map<String, dynamic>> publications,
  }) {
    final totalProperties = produits.length;
    final totalFavorites = produits.where((e) => e.favorite).length;
    final totalApproved = produits.where((e) => e.note >= 4).length;
    final totalRejected = totalProperties - totalApproved;
    final ownerOffers = publications
        .where((e) => e['kind'] == 'owner_offer')
        .length;
    final pendingItems = (publications.length - ownerOffers).clamp(0, 999999);

    final propertiesByType = <String, int>{};
    for (final property in produits) {
      propertiesByType[property.type] =
          (propertiesByType[property.type] ?? 0) + 1;
    }
    final totalStudents =
        propertiesByType['Studio'] ?? propertiesByType['student'] ?? 0;

    final averagePrice = produits.isEmpty
        ? 0.0
        : produits.fold<int>(0, (sum, item) => sum + item.prix) /
              produits.length;

    final recentPublications = publications.reversed.take(4).toList();

    final recentActivities = <AdminActivityData>[
      ...recentPublications.map(
        (item) => AdminActivityData(
          type: 'property',
          title: (item['title'] ?? 'Nouvelle annonce ajoutee').toString(),
          subtitle:
              '${(item['city'] ?? 'Ville').toString()} - ${(item['type'] ?? 'Publication').toString()}',
        ),
      ),
      if (produits.isNotEmpty)
        AdminActivityData(
          type: 'student',
          title: 'Utilisateur inscrit',
          subtitle: '${produits.length} logements suivis',
        ),
    ];

    final safeRecentActivities = recentActivities.isEmpty
        ? const [
            AdminActivityData(
              type: 'empty',
              title: 'Aucune activite recente',
              subtitle: 'Les nouvelles annonces apparaitront ici',
            ),
          ]
        : recentActivities.take(3).toList();

    final ownerItems = recentPublications
        .where((item) => item['kind'] == 'owner_offer')
        .take(3)
        .toList();

    final approvalNotifications = ownerItems.isEmpty
        ? const [
            AdminApprovalData(
              title: 'Aucune demande en attente',
              subtitle: 'Les approbations admin s afficheront ici',
              status: 'approved',
              target: 'none',
            ),
          ]
        : ownerItems
              .map(
                (item) => AdminApprovalData(
                  title: (item['title'] ?? 'Proprietaire').toString(),
                  subtitle:
                      'Demande pour ${(item['city'] ?? 'ville').toString()} approuvee',
                  status: 'approved',
                  target: 'owner_publication',
                ),
              )
              .toList();

    final userManagementItems = produits.isEmpty
        ? const [
            AdminUserManagementData(
              userId: 0,
              name: 'Aucun utilisateur',
              email: 'Aucune donnee disponible',
              role: 'Etudiant',
              status: 'Inactif',
            ),
          ]
        : produits.take(6).map((property) {
            final sanitizedName = property.nom.trim().isEmpty
                ? 'Utilisateur'
                : property.nom;
            final emailBase = sanitizedName.toLowerCase().replaceAll(' ', '.');
            final isActive = property.favorite || property.note >= 4;
            return AdminUserManagementData(
              userId: 0,
              name: sanitizedName,
              email: '$emailBase@smartstay.com',
              role: property.type.toLowerCase().contains('studio')
                  ? 'Etudiant'
                  : 'Locataire',
              status: isActive ? 'Actif' : 'En attente',
            );
          }).toList();

    final ownerManagementItems = ownerItems.isEmpty
        ? const [
            AdminOwnerManagementData(
              logementId: 0,
              ownerName: 'Aucun proprietaire',
              propertyTitle: 'Aucune publication',
              city: 'Aucune ville',
              status: 'Vide',
              amount: '-',
              property: null,
            ),
          ]
        : ownerItems.map((item) {
            final ownerName =
                (item['ownerName'] ?? item['title'] ?? 'Proprietaire')
                    .toString();
            final price = item['price'];
            final amount = price is int ? '$price TND' : '${price ?? '-'} TND';
            final isApproved = ((item['price'] as int?) ?? 0) > 0;
            return AdminOwnerManagementData(
              logementId: 0,
              ownerName: ownerName,
              propertyTitle: (item['title'] ?? 'Annonce proprietaire')
                  .toString(),
              city: (item['city'] ?? 'Ville inconnue').toString(),
              status: isApproved ? 'Approuve' : 'En attente',
              amount: amount,
              property: AdminPropertyData(
                id: (item['id'] ?? '0').toString(),
                logementId: item['id'] is int ? item['id'] as int : 0,
                nom: (item['title'] ?? 'Annonce proprietaire').toString(),
                type: (item['type'] ?? 'Logement').toString(),
                lieu: (item['city'] ?? 'Ville inconnue').toString(),
                prix: price is int ? price : 0,
                note: 0,
                imageUrl: '',
                description:
                    (item['description'] ?? 'Aucune description disponible')
                        .toString(),
                distance: 'Disponibilite a confirmer',
                facilities: const [],
                imageUrls: const [],
                rules: const [],
                address: item['address']?.toString(),
              ),
            );
          }).toList();

    return AdminDashboardData(
      totalProperties: totalProperties,
      totalFavorites: totalFavorites,
      totalApproved: totalApproved,
      totalRejected: totalRejected,
      ownerOffers: ownerOffers,
      pendingItems: pendingItems.toInt(),
      totalStudents: totalStudents,
      averagePrice: averagePrice,
      recentActivities: safeRecentActivities,
      approvalNotifications: approvalNotifications,
      latestProperties: produits.reversed.take(4).toList(),
      userManagementItems: userManagementItems,
      ownerManagementItems: ownerManagementItems,
    );
  }
}
