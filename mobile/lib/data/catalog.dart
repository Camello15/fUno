/// Catálogo ficticio incluido en la app para que funcione sin conexión.
/// Debe coincidir con backend/migrations/0002_catalog.sql.
class Driver {
  const Driver(this.id, this.name, this.team);

  final String id;
  final String name;
  final String team;
}

class Track {
  const Track(this.id, this.name);

  final String id;
  final String name;
}

const drivers = [
  Driver('drv-01', 'Lía Montalvo', 'Cóndor Racing'),
  Driver('drv-02', 'Teo Barzani', 'Cóndor Racing'),
  Driver('drv-03', 'Ingrid Solberg', 'Aurora GP'),
  Driver('drv-04', 'Nico Araya', 'Aurora GP'),
  Driver('drv-05', 'Kenji Morimoto', 'Escudería Volcán'),
  Driver('drv-06', 'Paula Quiroga', 'Escudería Volcán'),
  Driver('drv-07', 'Owen Fairbanks', 'Marea Motorsport'),
  Driver('drv-08', 'Samira Haddad', 'Marea Motorsport'),
  Driver('drv-09', 'Bruno Lacerda', 'Trueno Azul'),
  Driver('drv-10', 'Elena Petrescu', 'Trueno Azul'),
  Driver('drv-11', 'Dario Ferretti', 'Páramo Speed'),
  Driver('drv-12', 'Maya Okonkwo', 'Páramo Speed'),
];

const tracks = [
  Track('trk-costa', 'Circuito de la Costa'),
  Track('trk-andes', 'Autódromo de los Andes'),
  Track('trk-puerto', 'Trazado del Puerto'),
];

String driverName(String id) => drivers
    .firstWhere((d) => d.id == id, orElse: () => Driver(id, id, ''))
    .name;
