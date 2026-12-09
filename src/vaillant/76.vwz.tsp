import "@ebusd/ebus-typespec";
import "./_templates.tsp";
import "./b516_inc.tsp";
using Ebus;
using Ebus.Num;
using Ebus.Dtm;
using Ebus.Str;
namespace Vaillant;

// @zz(0x76)
namespace Vwz {
  // additions from PR 330 for HMU;0901;5103 / VWZ;0522;5103
  // Test menus on VWZ. EnableTest message needs to be sent before each of the read messages work.

  /** default *rs for user level "service" */
  @auth("service")
  @base(MF, 0x14, 0x5)
  model rs {
    @maxLength(2)
    ign: IGN;
  }

  /** default *ws for user level "service" */
  @write
  @auth("service")
  @base(MF, 0x14, 0x5)
  model ws_1 {
    @maxLength(3)
    @constValue("03FFFF")
    ignore: HEX;
  }

  /** enable test 3 way valve */
  @inherit(ws_1)
  @ext(0x2)
  model EnableTestThreeWayValve {}

  /** 3 way valve */
  @inherit(rs)
  @ext(0x2)
  model TestThreeWayValve {
    @values(Values_TestThreeWayValve)
    value: UCH;
  }

  /** enable test hwc temperature */
  @inherit(ws_1)
  @ext(0x2c)
  model EnableTestHwcTemp {}

  /** hwc temperature */
  @inherit(rs)
  @ext(0x2c)
  model TestHwcTemp {
    @unit("°C")
    @divisor(10)
    value: temps2;
  }

  /** enable test outdoor temperature */
  @inherit(ws_1)
  @ext
  model EnableTestOutdoorTemp {}

  /** outdoor temperature */
  @inherit(rs)
  @ext(0x45)
  model TestOutdoorTemp {
    @unit("°C")
    @divisor(10)
    value: temps2;
  }

  /** water side of the tower: request from the controller every 10 s with demand flags, answer with tank, supply and pressure */
  @passive
  @qq(0x10)
  @id(MF, 0x12, 0xf)
  model WaterSide {
    /** space heating demand */
    @out
    hcdemand: BI0;

    /** circulation pump on */
    @out
    circpump: BI1;

    /** 1 normal, 2 hot water loading */
    @out
    hwcmode: UCH;

    /** storage temperature */
    @in
    storagetemp: temp;

    /** multifunction input */
    @in
    mfinput: UCH;

    /** supply temperature in the tower */
    @in
    supplytemp: temp;

    /** water pressure */
    @in
    @unit("bar")
    @divisor(10)
    pressure: UCH;

    @in
    @maxLength(1)
    ign: IGN;
  }

  enum Values_TestThreeWayValve {
    heating: 0,
    dhw: 1,
  }

  /** included parts */
  union _includes {
    B516_inc,
  }
}
