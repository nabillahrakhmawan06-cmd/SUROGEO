<?xml version="1.0" encoding="UTF-8"?>
<StyledLayerDescriptor version="1.0.0"
  xmlns="http://www.opengis.net/sld" xmlns:ogc="http://www.opengis.net/ogc"
  xmlns:xlink="http://www.w3.org/1999/xlink" xmlns:xsi="http://www.w3.org/2001/XMLSchema-instance"
  xsi:schemaLocation="http://www.opengis.net/sld http://schemas.opengis.net/sld/1.0.0/StyledLayerDescriptor.xsd">
  <NamedLayer>
    <Name>rute_bus</Name>
    <UserStyle>
      <Title>Rute bus</Title>
      <FeatureTypeStyle>
        <Rule>
          <Title>Suroboyo Bus</Title>
          <ogc:Filter><ogc:PropertyIsEqualTo><ogc:PropertyName>moda</ogc:PropertyName><ogc:Literal>Suroboyo Bus</ogc:Literal></ogc:PropertyIsEqualTo></ogc:Filter>
          <LineSymbolizer>
            <Stroke><CssParameter name="stroke">#0f766e</CssParameter><CssParameter name="stroke-width">2.5</CssParameter><CssParameter name="stroke-opacity">0.8</CssParameter></Stroke>
          </LineSymbolizer>
        </Rule>
        <Rule>
          <Title>Wira Wiri</Title>
          <ogc:Filter><ogc:PropertyIsEqualTo><ogc:PropertyName>moda</ogc:PropertyName><ogc:Literal>Wira Wiri</ogc:Literal></ogc:PropertyIsEqualTo></ogc:Filter>
          <LineSymbolizer>
            <Stroke><CssParameter name="stroke">#7c3aed</CssParameter><CssParameter name="stroke-width">2.5</CssParameter><CssParameter name="stroke-opacity">0.8</CssParameter><CssParameter name="stroke-dasharray">8 4</CssParameter></Stroke>
          </LineSymbolizer>
        </Rule>
      </FeatureTypeStyle>
    </UserStyle>
  </NamedLayer>
</StyledLayerDescriptor>
