use strict;
use warnings;
use Test::More tests => 14;

use Geo::Gpx;

# GPX 1.0 lets other schemas add their own elements directly inside a
# point (xsd:any namespace="##other"). Geocaching.com Pocket Queries do
# this with <groundspeak:cache>, and Garmin does it with <gpxx:...>.
# Parsing such a file should not die.

my $gpx10 = <<'XML';
<?xml version="1.0" encoding="utf-8"?>
<gpx xmlns="http://www.topografix.com/GPX/1/0" version="1.0" creator="test"
     xmlns:groundspeak="http://www.groundspeak.com/cache/1/0/1"
     xmlns:gpxx="http://www.garmin.com/xmlschemas/GpxExtensions/v3">
  <wpt lat="38.040583" lon="-84.503717">
    <name>GCRB001</name>
    <desc>Asparagus Patch by DrBacchus, Traditional Cache (1.5/2)</desc>
    <sym>Geocache</sym>
    <type>Geocache|Traditional Cache</type>
    <groundspeak:cache id="7000001" available="True" archived="False">
      <groundspeak:name>Asparagus Patch</groundspeak:name>
      <groundspeak:difficulty>1.5</groundspeak:difficulty>
      <groundspeak:encoded_hints>Under the big rock</groundspeak:encoded_hints>
    </groundspeak:cache>
  </wpt>
  <rte>
    <name>Route</name>
    <rtept lat="38.0" lon="-84.5"><name>R1</name><gpxx:RoutePointExtension/></rtept>
  </rte>
  <trk>
    <name>Track</name>
    <trkseg>
      <trkpt lat="38.1" lon="-84.6"><ele>300</ele><gpxx:Temperature>21</gpxx:Temperature></trkpt>
    </trkseg>
  </trk>
</gpx>
XML

my $o = eval { Geo::Gpx->new( xml => $gpx10 ) };
is( $@, '', 'GPX 1.0 with foreign elements in points parses' );
isa_ok( $o, 'Geo::Gpx' );

SKIP: {
    skip 'parse failed', 9 unless $o;

    is( $o->waypoints_count, 1, 'one waypoint' );
    my $w = $o->waypoints(1);
    is( $w->name, 'GCRB001',          'waypoint name kept' );
    is( $w->sym,  'Geocache',         'waypoint sym kept' );
    is( $w->type, 'Geocache|Traditional Cache', 'waypoint type kept' );
    ok( !exists $w->{'groundspeak:cache'}, 'foreign element is not stored as a field' );

    is( $o->routes(1)->{points}[0]->name, 'R1', 'route point with a foreign element parses' );
    is( $o->tracks(1)->{segments}[0]{points}[0]->ele, 300, 'track point with a foreign element parses' );

    my $again = eval { Geo::Gpx->new( xml => $o->xml ) };
    is( $again && $again->waypoints(1)->name, 'GCRB001', 'xml() output parses again' );
    unlike( $o->xml, qr/groundspeak/, 'xml() does not write the foreign element back' );
}

# GPX 1.1 <extensions> still work as before
my $gpx11 = <<'XML';
<?xml version="1.0" encoding="utf-8"?>
<gpx xmlns="http://www.topografix.com/GPX/1/1" version="1.1" creator="test">
  <wpt lat="38.0" lon="-84.5">
    <name>HOME</name>
    <extensions><note>kept</note></extensions>
  </wpt>
</gpx>
XML
my $e = Geo::Gpx->new( xml => $gpx11 );
is( $e->waypoints(1)->extensions, 'kept', 'GPX 1.1 extensions are kept as before' );

# Building a point by hand is still strict
eval { Geo::Gpx::Point->new( lat => 1, lon => 2, 'groundspeak:cache' => 'x' ) };
like( $@, qr/field 'groundspeak:cache' not supported/, 'Point->new still rejects unknown fields' );
eval { Geo::Gpx::Point->new( lat => 1, lon => 2, nonsense => 1 ) };
like( $@, qr/field 'nonsense' not supported/, 'Point->new still rejects typos' );
