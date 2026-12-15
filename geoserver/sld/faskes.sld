<?xml version="1.0" encoding="UTF-8"?>
<StyledLayerDescriptor version="1.0.0"
  xmlns="http://www.opengis.net/sld" xmlns:ogc="http://www.opengis.net/ogc"
  xmlns:xlink="http://www.w3.org/1999/xlink" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xsi:schemaLocation="http://www.opengis.net/sld http://schemas.opengis.net/sld/1.0.0/StyledLayerDescriptor.xsd">
  <NamedLayer>
    <Name>faskes</Name>
    <UserStyle>
      <Title>Fasilitas kesehatan</Title>
      <FeatureTypeStyle>
        <Rule>
          <Title>Rumah Sakit</Title>
          <ogc:Filter><ogc:PropertyIsEqualTo><ogc:PropertyName>jenis</ogc:PropertyName><ogc:Literal>Rumah Sakit</ogc:Literal></ogc:PropertyIsEqualTo></ogc:Filter>
          <PointSymbolizer>
            <Graphic>
              <Mark>
                <WellKnownName>circle</WellKnownName>
                <Fill><CssParameter name="fill">#c53030</CssParameter></Fill>
                <Stroke><CssParameter name="stroke">#1a202c</CssParameter><CssParameter name="stroke-width">0.8</CssParameter></Stroke>
              </Mark>
              <Size>10</Size>
            </Graphic>
          </PointSymbolizer>
        </Rule>
        <Rule>
          <Title>Puskesmas</Title>
          <ogc:Filter><ogc:PropertyIsEqualTo><ogc:PropertyName>jenis</ogc:PropertyName><ogc:Literal>Puskesmas</ogc:Literal></ogc:PropertyIsEqualTo></ogc:Filter>
          <PointSymbolizer>
            <Graphic>
              <Mark>
                <WellKnownName>circle</WellKnownName>
                <Fill><CssParameter name="fill">#dd6b20</CssParameter></Fill>
                <Stroke><CssParameter name="stroke">#1a202c</CssParameter><CssParameter name="stroke-width">0.8</CssParameter></Stroke>
              </Mark>
              <Size>9</Size>
            </Graphic>
          </PointSymbolizer>
        </Rule>
      </FeatureTypeStyle>
    </UserStyle>
  </NamedLayer>
</StyledLayerDescriptor>
