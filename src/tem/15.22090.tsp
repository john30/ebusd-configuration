import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Tem;

// Bartl ECO 5 LS/HG air/water heat pump with TEM heat pump manager, scan "15;TEM;22090;0521;0102".
// Parameters are addressed directly by their TEM parameter number GG-PPP (as shown on the room display):
//   read:   QQ 15 0621 04 <GG> <0x80|PPP> 00 <module>   (module 0x42 heat pump/global, 0x44 2nd heat generator,
//           0x4a heating circuit, 0x4e hot water, 0x50 heat manager)
//   answer: <param id 2> <type> <unit> <max LE16> <min LE16> <value LE16>
// Writes are master-master telegrams to 0x10 with PBSB 0623, captured from the room display and verified by read-back.
// Parameters of the installer level answer "access denied" (ff 9f) unless the installer code is active, so they are omitted.
namespace _22090 {
  enum Values_wp_status {
    Abgeschaltet: 0,
    Heizbetrieb: 1,
    Vorlauf_Heizbetrieb: 2,
    Extern_gesperrt: 3,
    Kuehlbetrieb: 4,
    Vorlaufzeit_Kuehlbetrieb: 5,
    Vorlaufzeit_Abtaubetrieb: 6,
    Abtaubetrieb: 7,
    Stoerung: 8,
    Abtropfen: 9,
    DT_Ueberwachung: 10,
    Abtau_Vorheizung: 11,
    Abtauen_1: 12,
  }

  enum Values_wp_betriebswahl {
    Aus: 0,
    Automatik: 1,
    Handbetrieb_Heizen: 2,
    Handbetrieb_Kuehlen: 3,
    Waermequellenpumpe: 6,
  }

  enum Values_wm_status {
    Abgeschaltet: 0,
    Heizen: 1,
    Kuehlen: 2,
    Stoerung: 16,
  }

  enum Values_hk_status {
    Abgeschaltet: 0,
    Normal_Heizbetrieb: 1,
    Spar_Heizbetrieb: 3,
    Frostschutzbetrieb: 4,
    Zwangsabnahme: 5,
    Zwangsdrosselung: 6,
    Ferienbetrieb: 7,
    Partybetrieb: 8,
    Normal_Kuehlbetrieb: 9,
    Spar_Kuehlbetrieb: 11,
    Stoerung: 12,
    Handbetrieb: 13,
    Schutz_Kuehlbetrieb: 14,
    Partybetrieb_Kuehlen: 15,
    Austrocknung_Aufheizphase: 16,
    Austrocknung_Stationaerphase: 17,
    Austrocknung_Abkuehlphase: 18,
    Austrocknung_Endphase: 19,
  }

  enum Values_hk_betriebswahl {
    Automatikbetrieb_1: 1,
    Automatikbetrieb_2: 2,
    Automatikbetrieb_3: 3,
    Normalbetrieb: 4,
    Sparbetrieb: 5,
    Standbybetrieb_WW_frei: 6,
    Handbetrieb_Heizen: 7,
  }

  enum Values_ww_status {
    Abgeschaltet: 0,
    Normal_Ladebetrieb: 1,
    Komfort_Ladebetrieb: 2,
    Zwangsdrosselung: 3,
    Zwangsladung: 4,
    Stoerung: 5,
  }

  enum Values_ww_betriebswahl {
    keine_Ladung: 0,
    Automatik: 1,
    Normaltemperatur: 2,
    Gemaess_Fuehlerkreis: 5,
  }

  enum Values_wm_betriebswahl {
    Aus: 0,
    Automatik: 1,
    Handbetrieb: 2,
  }

  enum Values_zh_status {
    Abgeschaltet: 0,
    Heizbetrieb: 1,
    Vorlauf_Heizbetrieb: 2,
    Extern_gesperrt: 3,
    Kuehlbetrieb: 4,
    Vorlaufzeit_Kuehlbetrieb: 5,
    Vorlaufzeit_Abtaubetrieb: 6,
    Abtaubetrieb: 7,
    Stoerung: 8,
    Abtropfen: 9,
    DT_Ueberwachung: 10,
    Abtau_Vorheizung: 11,
    Abtauen_1: 12,
    Bivalenzabschaltung: 26,
  }

  /** Energie kWh-Anteil */
  @unit("kWh")
  @divisor(10)
  scalar energy_kwh extends SIN;

  /** Energie MWh-Anteil */
  @unit("MWh")
  scalar energy_mwh extends UIN;

  /** Leistung */
  @unit("kW")
  @divisor(100)
  scalar power100 extends UIN;

  /** Volumenstrom */
  @unit("l/min")
  @divisor(10)
  scalar flow10 extends SIN;

  /** Minuten */
  @unit("min")
  scalar minutes extends UIN;

  /** Temperatur ganzzahlig */
  @unit("°C")
  scalar temp_uin extends UIN;

  /** Datum als Tage seit 31.12.1899 (1 = 01.01.1900; ebusd DAY würde einen Tag zu spät anzeigen) */
  @unit("d")
  scalar temdate extends UIN;

  /** Ferienzeitraum (0 = leer) */
  model ferien {
    /** Beginn */
    start: temdate;

    /** Ende */
    end: temdate;

    @maxLength(6) ign: IGN;
  }

  /** Wärmepumpe */
  @zz(0x15)
  namespace Wp {
    /** default *r */
    @base(0x6, 0x21)
    model r {}

    /** WP Status 02-053 */
    @inherit(r)
    @ext(0x2, 0xb5, 0, 0x42)
    model Status {
      parameters: parameter1;

      @values(Values_wp_status)
      value: status;
    }

    /** Vorlauftemperatur Wärmeerzeuger 00-007 */
    @inherit(r)
    @ext(0, 0x87, 0, 0x42)
    model Vorlauf {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Rücklauftemperatur Wärmeerzeuger 00-008 */
    @inherit(r)
    @ext(0, 0x88, 0, 0x42)
    model Ruecklauf {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Vorlauftemperatur Sollwert Anforderung 01-007 */
    @inherit(r)
    @ext(0x1, 0x87, 0, 0x42)
    model Vorlauf_soll {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Wärmequelle Eintrittstemperatur 00-071 */
    @inherit(r)
    @ext(0, 0xc7, 0, 0x42)
    model Wq_ein {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Wärmequelle Austrittstemperatur 00-070 */
    @inherit(r)
    @ext(0, 0xc6, 0, 0x42)
    model Wq_aus {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Heißgastemperatur 00-072 */
    @inherit(r)
    @ext(0, 0xc8, 0, 0x42)
    model Heissgas {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Verdampfertemperatur 00-074 */
    @inherit(r)
    @ext(0, 0xca, 0, 0x42)
    model Verdampfer {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Betriebswahl Wärmeerzeuger 09-075 */
    @inherit(r)
    @ext(0x9, 0xcb, 0, 0x42)
    model Betriebswahl {
      parameters: parameter1;

      @values(Values_wp_betriebswahl)
      value: status;
    }

    /** Erfolgreiche Abtauzyklen 02-062 */
    @inherit(r)
    @ext(0x2, 0xbe, 0, 0x42)
    model Abtau_ok {
      parameters: parameter1;
      value: UIN;
    }

    /** Erfolglose Abtauzyklen 02-063 */
    @inherit(r)
    @ext(0x2, 0xbf, 0, 0x42)
    model Abtau_fehl {
      parameters: parameter1;
      value: UIN;
    }

    /** Schaltzyklen Kompressor 02-080 */
    @inherit(r)
    @ext(0x2, 0xd0, 0, 0x42)
    model Schaltzyklen {
      parameters: parameter2;
      value: HCD;
    }

    /** Betriebsstunden Kompressor 02-081 */
    @inherit(r)
    @ext(0x2, 0xd1, 0, 0x42)
    model Betriebsstunden {
      parameters: parameter2;
      value: hcd100;
    }

    /** DT Referenz 1 02-064 */
    @inherit(r)
    @ext(0x2, 0xc0, 0, 0x42)
    model DT_Referenz {
      parameters: parameter_temp10K;
      value: temp10K;
    }

    /** Volumenstrom Energiemessung 21-002 */
    @inherit(r)
    @ext(0x15, 0x82, 0, 0x42)
    model Volumenstrom {
      parameters: parameter1;
      value: flow10;
    }
  }

  /** Zusatzheizung (Heizstab) */
  @zz(0x15)
  namespace Zh {
    /** default *r */
    @base(0x6, 0x21)
    model r {}

    /** Status Zusatzheizung 02-053 */
    @inherit(r)
    @ext(0x2, 0xb5, 0, 0x44)
    model Zh_Status {
      parameters: parameter1;

      @values(Values_zh_status)
      value: status;
    }

    /** Vorlauf Sollwert Anforderung Zusatzheizung 01-007 */
    @inherit(r)
    @ext(0x1, 0x87, 0, 0x44)
    model Zh_Vorlauf_soll {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Schaltzyklen Zusatzheizung 02-080 */
    @inherit(r)
    @ext(0x2, 0xd0, 0, 0x44)
    model Zh_Schaltzyklen {
      parameters: parameter2;
      value: HCD;
    }

    /** Betriebsstunden Zusatzheizung 02-081 */
    @inherit(r)
    @ext(0x2, 0xd1, 0, 0x44)
    model Zh_Betriebsstunden {
      parameters: parameter2;
      value: hcd100;
    }

    /** Heizenergie Zusatzheizung kWh-Anteil 23-001 */
    @inherit(r)
    @ext(0x17, 0x81, 0, 0x44)
    model Zh_Heizen_kWh {
      parameters: parameter1;
      value: energy_kwh;
    }

    /** Heizenergie Zusatzheizung MWh-Anteil 23-010 */
    @inherit(r)
    @ext(0x17, 0x8a, 0, 0x44)
    model Zh_Heizen_MWh {
      parameters: parameter1;
      value: energy_mwh;
    }
  }

  /** Wärmemanager */
  @zz(0x15)
  namespace Wm {
    /** default *r */
    @base(0x6, 0x21)
    model r {}

    /** Anlagetemperatur 00-107 */
    @inherit(r)
    @ext(0, 0xeb, 0, 0x50)
    model Anlage {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Anlagetemperatur Sollwert 01-107 */
    @inherit(r)
    @ext(0x1, 0xeb, 0, 0x50)
    model Anlage_soll {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Puffertemperatur oben 00-015 */
    @inherit(r)
    @ext(0, 0x8f, 0, 0x50)
    model Puffer_oben {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Status Wärmemanager 02-054 */
    @inherit(r)
    @ext(0x2, 0xb6, 0, 0x50)
    model Wm_Status {
      parameters: parameter1;

      @values(Values_wm_status)
      value: status;
    }

    /** Anlage Sollwert Warmwasserbetrieb 01-097 */
    @inherit(r)
    @ext(0x1, 0xe1, 0, 0x50)
    model Anlage_soll_ww {
      parameters: parameter1;
      value: temp_uin;
    }

    /** Betriebswahl Wärmemanager 06-015 */
    @inherit(r)
    @ext(0x6, 0x8f, 0, 0x50)
    model Wm_Betriebswahl {
      parameters: parameter1;

      @values(Values_wm_betriebswahl)
      value: status;
    }
  }

  /** Heizkreis */
  @zz(0x15)
  namespace Hk {
    /** default *r */
    @base(0x6, 0x21)
    model r {}

    /** default *w (master-master to 0x10, as sent by the room display) */
    @write
    @zz(0x10)
    @base(0x6, 0x23)
    model w {}

    /** default *r for 0622 reads */
    @base(0x6, 0x22)
    model r22 {}

    /** Status Heizkreisregelung 02-051 */
    @inherit(r)
    @ext(0x2, 0xb3, 0, 0x4a)
    model Hk_Status {
      parameters: parameter1;

      @values(Values_hk_status)
      value: status;
    }

    /** Heizkreis Vorlauftemperatur 00-002 */
    @inherit(r)
    @ext(0, 0x82, 0, 0x4a)
    model Hk_Vorlauf {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Heizkreis Vorlauftemperatur Sollwert 01-002 */
    @inherit(r)
    @ext(0x1, 0x82, 0, 0x4a)
    model Hk_Vorlauf_soll {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Raumtemperatur Sollwert 01-001 */
    @inherit(r)
    @ext(0x1, 0x81, 0, 0x4a)
    model Raum_soll {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Betriebswahl Heizung 03-050 */
    @inherit(r)
    @ext(0x3, 0xb2, 0, 0x4a)
    model Hk_Betriebswahl {
      parameters: parameter1;

      @values(Values_hk_betriebswahl)
      value: status;
    }

    /** Betriebswahl Heizung 03-050 (parameter addressed) */
    @inherit(w)
    @ext(0x3, 0xb2, 0, 0x4a)
    model Hk_Betriebswahl_set {
      @values(Values_hk_betriebswahl)
      value: status;
    }

    /** Normal Raumtemperatur 03-051 */
    @inherit(r)
    @ext(0x3, 0xb3, 0, 0x4a)
    model Raum_normal {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Normal Raumtemperatur 03-051 (parameter addressed) */
    @inherit(w)
    @ext(0x3, 0xb3, 0, 0x4a)
    model Raum_normal_set {
      value: temp10;
    }

    /** Spar Raumtemperatur 03-053 */
    @inherit(r)
    @ext(0x3, 0xb5, 0, 0x4a)
    model Raum_spar {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Spar Raumtemperatur 03-053 (parameter addressed) */
    @inherit(w)
    @ext(0x3, 0xb5, 0, 0x4a)
    model Raum_spar_set {
      value: temp10;
    }

    /** Raumschutztemperatur 03-000 */
    @inherit(r)
    @ext(0x3, 0x80, 0, 0x4a)
    model Raumschutz {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Heizgrenze Normalbetrieb 03-021 */
    @inherit(r)
    @ext(0x3, 0x95, 0, 0x4a)
    model Heizgrenze_normal {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Behaglichkeit 03-058 */
    @inherit(r)
    @ext(0x3, 0xba, 0, 0x4a)
    model Behaglichkeit {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Außentemperatur Mittelwert 02-020 */
    @inherit(r)
    @ext(0x2, 0x94, 0, 0x4a)
    model Aussen_mittel {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Ferien Heizkreis 03-071 Zeitraum 1 */
    @inherit(r22)
    @ext(0x3, 0xc7, 0, 0x4a)
    model Ferien1 {
      ...ferien;
    }

    /** Ferien Heizkreis 03-071 Zeitraum 1 (the display always writes all three periods) */
    @inherit(w)
    @ext(0x3, 0xc7, 0, 0x4a)
    model Ferien1_set {
      ...ferien;
    }

    /** Ferien Heizkreis 03-071 Zeitraum 2 */
    @inherit(r22)
    @ext(0x3, 0xc7, 0x1, 0x4a)
    model Ferien2 {
      ...ferien;
    }

    /** Ferien Heizkreis 03-071 Zeitraum 2 */
    @inherit(w)
    @ext(0x3, 0xc7, 0x1, 0x4a)
    model Ferien2_set {
      ...ferien;
    }

    /** Ferien Heizkreis 03-071 Zeitraum 3 */
    @inherit(r22)
    @ext(0x3, 0xc7, 0x2, 0x4a)
    model Ferien3 {
      ...ferien;
    }

    /** Ferien Heizkreis 03-071 Zeitraum 3 */
    @inherit(w)
    @ext(0x3, 0xc7, 0x2, 0x4a)
    model Ferien3_set {
      ...ferien;
    }
  }

  /** Warmwasser */
  @zz(0x15)
  namespace Ww {
    /** default *r */
    @base(0x6, 0x21)
    model r {}

    /** default *w (master-master to 0x10, as sent by the room display) */
    @write
    @zz(0x10)
    @base(0x6, 0x23)
    model w {}

    /** Status Warmwasserregelung 02-052 */
    @inherit(r)
    @ext(0x2, 0xb4, 0, 0x4e)
    model Ww_Status {
      parameters: parameter1;

      @values(Values_ww_status)
      value: status;
    }

    /** Warmwassertemperatur 00-004 */
    @inherit(r)
    @ext(0, 0x84, 0, 0x42)
    model Temp {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Warmwassertemperatur Sollwert aktuell 01-004 */
    @inherit(r)
    @ext(0x1, 0x84, 0, 0x4e)
    model Temp_soll {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Betriebswahl Warmwasser 05-050 */
    @inherit(r)
    @ext(0x5, 0xb2, 0, 0x4e)
    model Ww_Betriebswahl {
      parameters: parameter1;

      @values(Values_ww_betriebswahl)
      value: status;
    }

    /** Betriebswahl Warmwasser 05-050 (parameter addressed) */
    @inherit(w)
    @ext(0x5, 0xb2, 0, 0x4e)
    model Ww_Betriebswahl_set {
      @values(Values_ww_betriebswahl)
      value: status;
    }

    /** Normal Warmwassertemperatur 05-051 */
    @inherit(r)
    @ext(0x5, 0xb3, 0, 0x4e)
    model Normal_soll {
      parameters: parameter_temp10;
      value: temp10;
    }

    /** Normal Warmwassertemperatur 05-051 (parameter addressed) */
    @inherit(w)
    @ext(0x5, 0xb3, 0, 0x4e)
    model Normal_soll_set {
      value: temp10;
    }

    /** Partytimer Warmwasserbetrieb 02-011 */
    @inherit(r)
    @ext(0x2, 0x8b, 0, 0x4e)
    model Partytimer {
      parameters: parameter1;
      value: minutes;
    }
  }

  /** Globalfunktionen */
  @zz(0x15)
  namespace Gf {
    /** default *r */
    @base(0x6, 0x21)
    model r {}

    /** Außentemperatur 00-000 */
    @inherit(r)
    @ext(0, 0x80, 0, 0x42)
    model Aussen {
      parameters: parameter_temp10;
      value: temp10;
    }
  }

  /** Energiemessung (needs a flow meter; without one the counters are not meaningful) */
  @zz(0x15)
  namespace Energie {
    /** default *r */
    @base(0x6, 0x21)
    model r {}

    /** Heizleistung aktuell 23-003 */
    @inherit(r)
    @ext(0x17, 0x83, 0, 0x42)
    model Heizleistung {
      parameters: parameter1;
      value: power100;
    }

    /** Heizenergie kWh-Anteil (0-999.9) 23-001 */
    @inherit(r)
    @ext(0x17, 0x81, 0, 0x42)
    model Heizen_kWh {
      parameters: parameter1;
      value: energy_kwh;
    }

    /** Heizenergie MWh-Anteil 23-010 */
    @inherit(r)
    @ext(0x17, 0x8a, 0, 0x42)
    model Heizen_MWh {
      parameters: parameter1;
      value: energy_mwh;
    }

    /** Warmwasserenergie kWh-Anteil 23-006 */
    @inherit(r)
    @ext(0x17, 0x86, 0, 0x42)
    model Ww_kWh {
      parameters: parameter1;
      value: energy_kwh;
    }

    /** Warmwasserenergie MWh-Anteil 23-013 */
    @inherit(r)
    @ext(0x17, 0x8d, 0, 0x42)
    model Ww_MWh {
      parameters: parameter1;
      value: energy_mwh;
    }

    /** Abtauenergie kWh-Anteil 23-004 */
    @inherit(r)
    @ext(0x17, 0x84, 0, 0x42)
    model Abtau_kWh {
      parameters: parameter1;
      value: energy_kwh;
    }

    /** Abtauenergie MWh-Anteil 23-011 */
    @inherit(r)
    @ext(0x17, 0x8b, 0, 0x42)
    model Abtau_MWh {
      parameters: parameter1;
      value: energy_mwh;
    }
  }
}
