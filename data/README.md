# data/

지도 시각화(`src/korea_map.py`, `visualize_results.py`의 지역 지도)에 쓰는 시도 행정경계 shapefile을 두는 폴더입니다.
파일 용량(약 150 MB)이 커서 저장소에는 포함하지 않았습니다. **이 파일이 없어도 분석과 결과 저장은 정상 동작**하며, 지도 그림만 생략됩니다.

## 준비 방법

1. 통계청 SGIS(통계지리정보서비스) → 자료신청 → 센서스용 행정구역경계(시도) 를 내려받습니다.
2. 압축을 풀어 아래 이름으로 이 폴더에 둡니다.

```
data/BND_SIDO_PG.shp
data/BND_SIDO_PG.shx
data/BND_SIDO_PG.dbf
data/BND_SIDO_PG.prj
```

좌표계는 파일에 포함된 `.prj`를 읽은 뒤 코드에서 Web Mercator(EPSG:3857)로 변환해 배경지도와 겹칩니다.
