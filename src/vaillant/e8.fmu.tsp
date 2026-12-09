import "@ebusd/ebus-typespec";
import "./_templates.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Str;
namespace Vaillant;

// @zz(0xe8)
namespace Fmu {
  // FMU00 fan unit of the aroTHERM outdoor unit (SW 0203, HW 6502), driven by the hmu acting as master 03

  /** outdoor fan speed, sent by the hmu every 10 s */
  @passive
  @qq(0x03)
  @id(MF, 0x12, 0xb)
  model FanSpeed {
    /** target speed */
    @out
    @unit("rpm")
    target: UIN;

    /** second speed value (about 97 % of the target below 680 rpm, target minus 677 above), meaning unclear */
    @out
    @unit("rpm")
    target2: UIN;

    @out
    @maxLength(1)
    ign: IGN;

    /** actual speed */
    @in
    @unit("rpm")
    actual: UIN;

    @in
    @maxLength(9)
    ign_1: IGN;
  }
}
