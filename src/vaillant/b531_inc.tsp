import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Str;
namespace Vaillant;

/** B531 external load power-consumption limitation */
namespace B531_inc {
  /** active B531 read */
  @base(MF, 0x31)
  model r {}

  /** passive gateway-observed B531 message */
  @passive
  @base(MF, 0x31)
  model u {}

  /** passive B531 write/update */
  @write
  @passive
  @base(MF, 0x31)
  model uw {}

  /** device-local LPC power limit */
  @inherit(uw)
  @ext(0x01)
  model LpcPowerLimit {
    /** 0xffff (65535) is the observed inactive/null sentinel */
    @unit("W")
    @factor(10)
    value: UIN;

    /** one-byte slave acknowledgement; semantic value intentionally ignored */
    @in
    @maxLength(1)
    ign: IGN;
  }

  /**
   * Nominal power metadata, available both as an active read and in
   * natural gateway traffic with the same correctly framed request. Two
   * independent Data Act comparisons confirm both U16 values at factor 10.
   * Active limitation behaviour is not yet verified.
   */
  @inherit(r, u)
  @ext(0x02)
  model LpcNominalPowerRange {
    /** minimum nominal power, confirmed against Vaillant Data Act export */
    @in
    @unit("W")
    @factor(10)
    minimumNominalPower: UIN;

    /** maximum nominal power, confirmed against Vaillant Data Act export */
    @in
    @unit("W")
    @factor(10)
    maximumNominalPower: UIN;
  }
}
