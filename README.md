# PyPSA_GESI

**한국 지역 단위 다중 에너지 시스템 최적화 모형** — 녹색에너지전략연구소(GESI)

PyPSA_GESI는 [PyPSA](https://pypsa.org)를 기반으로 만든 모형입니다.

- 한국을 11개 광역 권역으로 나누고, 1시간 × 1년(8,784시간) 해상도로 계산합니다.
- 전력·열·수소·전기차 부문의 설비 구성과 운영을 **비용 최소화 선형계획**으로 함께 산정합니다.
- 재생에너지 대량 도입 경로에서 ESS, 수전해, 히트펌프, V1G/V2G, 송전망 보강 같은 유연성 자원이 얼마나 필요한지, 정책 제약(CO₂ 상한, RPS, RE100)이 어떤 영향을 주는지 분석합니다.

📘 **모형 설명 페이지:** https://gesi2050.github.io/PyPSA_GESI/
📄 **상세 문서:** [`docs/MODEL.md`](docs/MODEL.md)

---

## 주요 특징

- **섹터 커플링**: 전력(EL) ↔ 열(H, 히트펌프·CHP·열저장) ↔ 수소(H2, 수전해·연료전지·저장) ↔ 전기차(EV, 급속/완속 패턴, V1G·V2G)
- **송전망**:
  - 권역 간 AC 선로(선형 조류)와 HVDC를 다룹니다.
  - 송전망 보강 지연 시나리오를 둘 수 있습니다.
  - 피크 시간대에만 선로 용량을 늘려 쓰는 유연운영 옵션이 있습니다.
- **정책 제약**: CO₂ 배출 상한(연도별 경로), 지역별 RPS, 데이터센터·반도체 Fab RE100, 석탄 이용률 상한, 운영예비력
- **분석 기능**:
  - MGA(비용 근사 최적 대안 탐색)
  - 다년도 순차 분석(설비 승계)
  - 주간 기동정지(UC)
- **엑셀 기반 입력**: `interface.xlsx` 한 파일에서 지역 선택, 설비, 수요, 시나리오, 정책 옵션을 모두 설정합니다.
- **결과 도구**:
  - 엑셀, CSV, NetCDF(.nc), 그림 파일로 자동 저장합니다.
  - 결과 시계열 뷰어와 결과 비교 뷰어(GUI)를 제공합니다.

## 빠른 시작

### 1. 환경 구성

```bash
conda create -n pypsa_env python=3.10
conda activate pypsa_env
pip install -r requirements.txt
# (선택) CPLEX: 대규모 문제에서 HiGHS보다 수 배 빠름. 라이선스 필요
conda install -c ibmdecisionoptimization cplex
```

솔버는 자동으로 선택합니다. CPLEX를 먼저 찾고, 없으면 HiGHS, 그것도 없으면 GLPK를 씁니다.

### 2. 입력 설정

`interface.xlsx`를 엽니다.

- `지역 선택` 시트에서 분석 지역을 고릅니다.
- `인터페이스` 시트에서 연도·시나리오, 설비용량, 수요를 정합니다.
- `입력시트`에서 정책·기술 옵션을 설정합니다.

각 옵션의 의미는 [docs/MODEL.md §6](docs/MODEL.md#6-입력-데이터-interfacexlsx)에 정리되어 있습니다.

### 3. 실행

```bash
conda activate pypsa_env
python PyPSA_GUI.py
```

Windows에서는 `run_full_analysis.bat`를 더블클릭해도 됩니다. 다른 경로의 Python을 쓰려면 환경변수 `PYPSA_PYTHON`에 지정하세요.

실행 순서는 다음과 같습니다.

1. `interface.xlsx`에서 `integrated_input_data.xlsx`를 자동으로 만듭니다.
2. 네트워크를 생성하고 최적화합니다.
3. `results/<YYYYMMDD_HHMMSS>/`에 결과를 저장합니다.

### 4. 결과 보기

- `Analysis_Window_Viewer.bat`: 결과 폴더의 시계열·수급을 GUI로 봅니다. 결과 폴더를 bat 파일 위로 끌어다 놓아도 됩니다.
- `Compare_Results.bat`: 여러 결과 폴더를 나란히 비교합니다.

## 폴더 구조

```
PyPSA_GESI/
├─ PyPSA_GUI.py                 # 모형 본체 (입력→네트워크→최적화→결과)
├─ interface.xlsx               # 입력 템플릿 (사용자 편집 파일)
├─ visualize_results.py         # 결과 그림
├─ carryover_sheet.py           # 다음 연도 설비 승계표 생성
├─ analysis_window_*.py         # 결과 시계열 뷰어
├─ compare_results*.py          # 결과 비교 뷰어
├─ src/
│  ├─ process_regional_excel.py # interface.xlsx → PyPSA 컴포넌트 표 변환
│  ├─ regional_selector.py
│  ├─ regional_data_manager.py
│  ├─ create_integrated_data*.py
│  └─ korea_map.py              # 지역 지도 (data/ 의 shapefile 필요, 선택)
├─ data/README.md               # 행정경계 shapefile 준비 방법
├─ docs/                        # 모형 문서 + GitHub Pages 사이트
├─ PyPSA_Analysis.spec, build_exe.bat, rthooks/   # 실행파일(exe) 빌드
└─ *.bat                        # 실행·뷰어 바로가기
```

## 실행파일(exe) 배포

```bash
build_exe.bat
```

`dist/PyPSA_Analysis/` 폴더 전체를 배포하면 됩니다. Python이 없는 PC에서도 `interface.xlsx`를 채운 뒤 `PyPSA_Analysis.exe`를 실행할 수 있으며, 이때 솔버는 HiGHS를 씁니다.

## 계산 요구사항

| 항목 | 권장 |
|---|---|
| 메모리 | 32 GB 이상 (11개 권역 × 8,784시간) |
| CPU | 다중 코어 (CPLEX Barrier는 병렬 처리됨) |
| 소요 시간 | CPLEX 기준 1회 20~30분 (32스레드 PC 참고값) |

## 문서

- [모형 설명 페이지 (GitHub Pages)](https://gesi2050.github.io/PyPSA_GESI/)
- [docs/MODEL.md](docs/MODEL.md): 정식화, 제약식, 부문별 상세, 입력 셀 목록, 결과 시트, 한계

## 인용

이 모형을 연구에 사용할 경우 다음과 같이 인용해 주세요.

> 녹색에너지전략연구소(GESI), *PyPSA_GESI: 한국 지역 단위 다중 에너지 시스템 최적화 모형*, https://github.com/gesi2050/PyPSA_GESI

PyPSA 프레임워크 인용:

> T. Brown, J. Hörsch, D. Schlachtberger, *PyPSA: Python for Power System Analysis*, Journal of Open Research Software, 6(1), 2018. https://doi.org/10.5334/jors.188

## 라이선스

라이선스는 연구소 방침에 따라 추가할 예정입니다. 그 전까지 사용·재배포는 GESI에 문의해 주세요.
