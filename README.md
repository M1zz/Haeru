# 해루 (Haeru)

해루질하는 사람을 위한 "합법·안전 간조" 앱의 MVP. 물때를 표로 보여주지 않고, 판단으로 바꿔서 보여준다.

- **이번 주 해루질 좋은 밤**: 밤 간조만 골라 "21:10 ~ 01:13 가능", 빠짐 정도(많이/보통/적게)로 정리
- **철수 마감**: 들물이 작업 기준 수위를 넘는 시각에서 안전 여유를 뺀 시각
- **철수 알림**: "들어가요"를 누르면 간조, 마감 30분 전, 15분 전, 마감 시각에 알림(Time Sensitive)
- **금어기·금지체장**: 오늘 금어기인 종을 홈에 표시, 종별 규칙과 지역 차이
- **물때 그림**: 시각을 읽고 상상하지 않도록, 물이 빠지고 갯벌(모래색)이 드러났다 다시 차는 모습을 그림으로. 나와야 하는 구간은 빨간색
- **일본 기준항**: 일본 기상청(気象庁) 조석표로 하카타·아리아케해·히로시마·도쿄만 등 30곳. 인증키 없이 동작
- **자세히 보기**: 원본 물때표(고조/저조, 조위)는 한 단계 아래에

## 실행

1. `Haeru.xcodeproj`를 Xcode 16 이상에서 열기 (iOS 17+)
2. Signing & Capabilities에서 Team 선택, 필요하면 Bundle ID(`com.leeo.haeru`) 변경
3. 한국 물때는 앱에 들어 있어 바로 나온다. 인증키는 앱에 없다
4. 다음 해 물때 넣기: [국립해양조사원_조석예보(고, 저조)](https://www.data.go.kr/data/15156018/openapi.do) 인증키를 `~/.config/haeru/data-go-kr.key` 에 두고 `python3 tools/fetch_tides.py 20271230 20281231` (하루 한도 10,000번, 이틀에 나눠 받는다)

## 구조

```
Haeru/
  App/       HaeruApp, RootView
  Models/    Station(기준항 29곳), TideModels, SpeciesRule(금어기 데이터)
  Engine/    TideCurve(코사인 보간·교차시각), LowTidePlanner(판단 로직), Formatters
  Services/  KoreaTideTable(앱에 담긴 1년 치), JMATideClient · TideRepository(일본),
             SessionNotifier, LocationProvider
  Store/     AppStore(@Observable)
  Views/     Home, WindowDetail(차트), Rules, Settings
```

## 판단 로직

- 15일치 고·저조를 받아 그 기간의 최저 저조~최고 고조 대비 이 간조의 위치로 빠짐 정도 결정 (<10% 많이, <22% 보통)
- 작업 기준 수위 = 간조 + 다음 들물 조차 × 30% (보수적 20%)
- 들어가도 되는 때 = 날물이 기준 수위 아래로 내려가는 시각
- 철수 마감 = 들물이 기준 수위를 넘는 시각 − 안전 여유(기본 30분)

## API 메모

- Endpoint: `https://apis.data.go.kr/1192136/tideFcstHghLw/GetTideFcstHghLwApiService`
- Params: `serviceKey, obsCode, reqDate(yyyyMMdd), type=json, pageNo, numOfRows`
- Item: `predcDt`, `predcTdlvVl`(cm), `extrSe`(홀수 고조/짝수 저조), `obsvtrNm`
- `extrSe`를 그대로 믿지 않고 이웃 극값과 비교해 고/저를 다시 판정함

### 일본 (気象庁 潮位表)

- 파일: `https://www.data.jma.go.jp/kaiyou/data/db/tide/suisan/txt/{연도}/{지점기호}.txt` (지점·연도마다 한 파일, 키 없음)
- 한 줄이 하루: 1–72열 매시 조위, 73–78열 `YYMMDD`, 79–80열 지점기호, 81–108열 만조 4개, 109–136열 간조 4개 (`HHMM` + 조위 3자리, 없으면 `9999`)
- 금어기·금지체장 데이터는 한국 법이라 일본 기준항에서는 대신 어업권 안내를 보여줌

## 다음 단계

- 마을어장·양식장 구역 데이터 확보 (가장 큰 차별점이자 가장 큰 리스크)
- TideBED API(좌표 기반 예측 조위)로 기준항 대신 실제 갯벌 좌표 예보
- Live Activity / Apple Watch 컴플리케이션으로 철수 카운트다운
- 카메라 기반 금지체장 판정
